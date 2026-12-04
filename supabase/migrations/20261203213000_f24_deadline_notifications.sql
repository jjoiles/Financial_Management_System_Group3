
-- ============================================================
-- F24.2: Automated reminders, escalations and deduplication
-- ============================================================
-- #139 Reminder processing
-- #140 Overdue escalations
-- #141 Duplicate notification prevention
--
-- Reminders: assigned reviewers, within 24 hours of deadline.
-- Escalations: administrators, after deadline passes.
-- Scheduler: every 5 minutes using pg_cron.
-- ============================================================

-- ------------------------------------------------------------
-- 0. Verify the scheduler prerequisite.
-- pg_cron is installed separately by the local Supabase setup.
-- Do not reinstall or move the existing extension.
-- ------------------------------------------------------------

DO $f24$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_extension
        WHERE extname = 'pg_cron'
    ) THEN
        RAISE EXCEPTION
            'F24 requires pg_cron. Enable pg_cron before applying this migration.';
    END IF;

    IF pg_catalog.to_regclass('cron.job') IS NULL THEN
        RAISE EXCEPTION
            'F24 requires the cron.job table, but it was not found.';
    END IF;
END;
$f24$;

GRANT USAGE ON SCHEMA cron TO postgres;


-- ------------------------------------------------------------
-- 1. Notification event audit table
-- ------------------------------------------------------------

CREATE TABLE public.f24_notification_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    request_id UUID NOT NULL
        REFERENCES public.financial_requests(id)
        ON DELETE CASCADE,

    approval_stage_id UUID NOT NULL
        REFERENCES public.approval_stage_tracking(id)
        ON DELETE CASCADE,

    workflow_revision INTEGER NOT NULL,

    queue_id TEXT NOT NULL,

    notification_type TEXT NOT NULL
        CHECK (notification_type IN ('reminder', 'escalation')),

    deadline_at TIMESTAMPTZ NOT NULL,

    recipient_count INTEGER NOT NULL DEFAULT 0
        CHECK (recipient_count >= 0),

    outcome TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            outcome IN (
                'pending',
                'delivered',
                'unassigned',
                'inactive'
            )
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    last_processed_at TIMESTAMPTZ,

    CONSTRAINT f24_event_stage_type_unique
        UNIQUE (approval_stage_id, notification_type)
);

CREATE INDEX f24_events_request_idx
ON public.f24_notification_events(request_id, created_at DESC);

CREATE INDEX f24_events_stage_idx
ON public.f24_notification_events(approval_stage_id);


-- ------------------------------------------------------------
-- 2. Individual recipient notifications
-- ------------------------------------------------------------

CREATE TABLE public.f24_notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    event_id UUID NOT NULL
        REFERENCES public.f24_notification_events(id)
        ON DELETE CASCADE,

    request_id UUID NOT NULL
        REFERENCES public.financial_requests(id)
        ON DELETE CASCADE,

    approval_stage_id UUID NOT NULL
        REFERENCES public.approval_stage_tracking(id)
        ON DELETE CASCADE,

    recipient_user_id UUID NOT NULL
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    notification_type TEXT NOT NULL
        CHECK (notification_type IN ('reminder', 'escalation')),

    request_number TEXT NOT NULL,

    queue_id TEXT NOT NULL,

    stage_name TEXT NOT NULL,

    title TEXT NOT NULL,

    message TEXT NOT NULL,

    deadline_at TIMESTAMPTZ NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    read_at TIMESTAMPTZ,

    CONSTRAINT f24_notification_recipient_unique
        UNIQUE (event_id, recipient_user_id)
);

CREATE INDEX f24_notifications_recipient_idx
ON public.f24_notifications(
    recipient_user_id,
    created_at DESC
);

CREATE INDEX f24_notifications_request_idx
ON public.f24_notifications(request_id);


-- ------------------------------------------------------------
-- 3. Row-level security and permissions
-- ------------------------------------------------------------

ALTER TABLE public.f24_notification_events
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.f24_notifications
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.f24_notification_events
FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON public.f24_notifications
FROM PUBLIC, anon, authenticated, service_role;

GRANT SELECT ON public.f24_notification_events
TO authenticated;

GRANT SELECT ON public.f24_notifications
TO authenticated;

GRANT UPDATE (read_at)
ON public.f24_notifications
TO authenticated;


-- Administrators can inspect the delivery audit.
CREATE POLICY "F24 administrators view notification audit"
ON public.f24_notification_events
FOR SELECT
TO authenticated
USING (
    public.f16_is_admin()
);


-- Recipients can view their own authorized notifications.
CREATE POLICY "F24 recipients view their notifications"
ON public.f24_notifications
FOR SELECT
TO authenticated
USING (
    recipient_user_id = auth.uid()
    AND (
        (
            notification_type = 'reminder'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'reviewer'::public.app_role
            )
        )
        OR
        (
            notification_type = 'escalation'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'admin'::public.app_role
            )
        )
    )
);


-- Recipients can only update their own read state.
CREATE POLICY "F24 recipients update their read status"
ON public.f24_notifications
FOR UPDATE
TO authenticated
USING (
    recipient_user_id = auth.uid()
    AND (
        (
            notification_type = 'reminder'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'reviewer'::public.app_role
            )
        )
        OR
        (
            notification_type = 'escalation'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'admin'::public.app_role
            )
        )
    )
)
WITH CHECK (
    recipient_user_id = auth.uid()
    AND (
        (
            notification_type = 'reminder'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'reviewer'::public.app_role
            )
        )
        OR
        (
            notification_type = 'escalation'
            AND EXISTS (
                SELECT 1
                FROM public.user_roles ur
                WHERE ur.user_id = auth.uid()
                  AND ur.role = 'admin'::public.app_role
            )
        )
    )
);


-- ------------------------------------------------------------
-- 4. Automated deadline processing
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.f24_process_deadline_notifications()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    reminder_events_created INTEGER := 0;
    escalation_events_created INTEGER := 0;
    reminder_notifications_created INTEGER := 0;
    escalation_notifications_created INTEGER := 0;
BEGIN

    -- Prevent overlapping processing runs.
    IF NOT pg_catalog.pg_try_advisory_xact_lock(
        724240139::BIGINT
    ) THEN
        RETURN jsonb_build_object(
            'skipped', TRUE,
            'reason', 'Another F24 processing run is active.'
        );
    END IF;


    -- ========================================================
    -- A. Create approaching-deadline reminder events.
    -- ========================================================

    INSERT INTO public.f24_notification_events (
        request_id,
        approval_stage_id,
        workflow_revision,
        queue_id,
        notification_type,
        deadline_at
    )
    SELECT
        stage.request_id,
        stage.id,
        stage.workflow_revision,
        stage.queue_id,
        'reminder',
        stage.deadline_at
    FROM public.approval_stage_tracking stage
    JOIN public.financial_requests request
      ON request.id = stage.request_id
     AND request.workflow_revision = stage.workflow_revision
    WHERE stage.status = 'active'
      AND request.status IN (
          'submitted'::public.request_status,
          'under_review'::public.request_status
      )
      AND stage.deadline_at > pg_catalog.now()
      AND stage.deadline_at <= (
          pg_catalog.now() + INTERVAL '24 hours'
      )
    ON CONFLICT (
        approval_stage_id,
        notification_type
    )
    DO NOTHING;

    GET DIAGNOSTICS
        reminder_events_created = ROW_COUNT;


    -- ========================================================
    -- B. Create overdue escalation events.
    -- ========================================================

    INSERT INTO public.f24_notification_events (
        request_id,
        approval_stage_id,
        workflow_revision,
        queue_id,
        notification_type,
        deadline_at
    )
    SELECT
        stage.request_id,
        stage.id,
        stage.workflow_revision,
        stage.queue_id,
        'escalation',
        stage.deadline_at
    FROM public.approval_stage_tracking stage
    JOIN public.financial_requests request
      ON request.id = stage.request_id
     AND request.workflow_revision = stage.workflow_revision
    WHERE stage.status = 'active'
      AND request.status IN (
          'submitted'::public.request_status,
          'under_review'::public.request_status
      )
      AND stage.deadline_at <= pg_catalog.now()
    ON CONFLICT (
        approval_stage_id,
        notification_type
    )
    DO NOTHING;

    GET DIAGNOSTICS
        escalation_events_created = ROW_COUNT;


    -- ========================================================
    -- C. Deliver reminders to assigned reviewers.
    -- ========================================================

    INSERT INTO public.f24_notifications (
        event_id,
        request_id,
        approval_stage_id,
        recipient_user_id,
        notification_type,
        request_number,
        queue_id,
        stage_name,
        title,
        message,
        deadline_at
    )
    SELECT DISTINCT
        event.id,
        stage.request_id,
        stage.id,
        assignment.reviewer_user_id,
        'reminder',
        request.request_number,
        stage.queue_id,
        stage.stage_name,
        'Approval deadline approaching',
        pg_catalog.format(
            'Request %s requires review. Its approval deadline is approaching.',
            request.request_number
        ),
        stage.deadline_at
    FROM public.f24_notification_events event

    JOIN public.approval_stage_tracking stage
      ON stage.id = event.approval_stage_id

    JOIN public.financial_requests request
      ON request.id = stage.request_id
     AND request.workflow_revision = stage.workflow_revision

    JOIN public.approval_stage_reviewer_assignments assignment
      ON assignment.approval_stage_id = stage.id

    JOIN public.reviewer_queue_assignments queue_assignment
      ON queue_assignment.id = assignment.queue_assignment_id

    JOIN public.user_roles ur
      ON ur.user_id = assignment.reviewer_user_id
     AND ur.role = 'reviewer'::public.app_role

    WHERE event.notification_type = 'reminder'
      AND event.outcome IN ('pending', 'unassigned')
      AND stage.status = 'active'
      AND request.status IN (
          'submitted'::public.request_status,
          'under_review'::public.request_status
      )
      AND stage.deadline_at > pg_catalog.now()
      AND stage.deadline_at <= (
          pg_catalog.now() + INTERVAL '24 hours'
      )
      AND assignment.revoked_at IS NULL
      AND queue_assignment.is_active = TRUE
      AND queue_assignment.queue_id = stage.queue_id
      AND queue_assignment.reviewer_user_id =
          assignment.reviewer_user_id

    ON CONFLICT (event_id, recipient_user_id)
    DO NOTHING;

    GET DIAGNOSTICS
        reminder_notifications_created = ROW_COUNT;


    -- ========================================================
    -- D. Deliver escalations to current administrators.
    -- ========================================================

    INSERT INTO public.f24_notifications (
        event_id,
        request_id,
        approval_stage_id,
        recipient_user_id,
        notification_type,
        request_number,
        queue_id,
        stage_name,
        title,
        message,
        deadline_at
    )
    SELECT DISTINCT
        event.id,
        stage.request_id,
        stage.id,
        ur.user_id,
        'escalation',
        request.request_number,
        stage.queue_id,
        stage.stage_name,
        'Approval overdue - administrator attention required',
        pg_catalog.format(
            'Request %s is overdue in the %s approval queue.',
            request.request_number,
            stage.stage_name
        ),
        stage.deadline_at
    FROM public.f24_notification_events event

    JOIN public.approval_stage_tracking stage
      ON stage.id = event.approval_stage_id

    JOIN public.financial_requests request
      ON request.id = stage.request_id
     AND request.workflow_revision = stage.workflow_revision

    JOIN public.user_roles ur
      ON ur.role = 'admin'::public.app_role

    WHERE event.notification_type = 'escalation'
      AND event.outcome IN ('pending', 'unassigned')
      AND stage.status = 'active'
      AND request.status IN (
          'submitted'::public.request_status,
          'under_review'::public.request_status
      )
      AND stage.deadline_at <= pg_catalog.now()

    ON CONFLICT (event_id, recipient_user_id)
    DO NOTHING;

    GET DIAGNOSTICS
        escalation_notifications_created = ROW_COUNT;


    -- ========================================================
    -- E. Update delivery outcomes and inactive events.
    -- ========================================================

    UPDATE public.f24_notification_events event
    SET
        recipient_count = (
            SELECT pg_catalog.count(*)
            FROM public.f24_notifications notification
            WHERE notification.event_id = event.id
        ),
        outcome = CASE
            WHEN stage.status <> 'active'
              OR request.status NOT IN (
                  'submitted'::public.request_status,
                  'under_review'::public.request_status
              )
            THEN 'inactive'
            WHEN EXISTS (
                SELECT 1
                FROM public.f24_notifications notification
                WHERE notification.event_id = event.id
            )
            THEN 'delivered'
            ELSE 'unassigned'
        END,
        last_processed_at = pg_catalog.now()
    FROM public.approval_stage_tracking stage
    JOIN public.financial_requests request
      ON request.id = stage.request_id
     AND request.workflow_revision = stage.workflow_revision
    WHERE stage.id = event.approval_stage_id;


    RETURN jsonb_build_object(
        'skipped', FALSE,
        'reminderEventsCreated', reminder_events_created,
        'escalationEventsCreated', escalation_events_created,
        'reminderNotificationsCreated', reminder_notifications_created,
        'escalationNotificationsCreated', escalation_notifications_created,
        'processedAt', pg_catalog.now()
    );

END;
$$;


-- Only the database owner/scheduled job can invoke the processor.
REVOKE ALL
ON FUNCTION public.f24_process_deadline_notifications()
FROM PUBLIC, anon, authenticated, service_role;


-- ------------------------------------------------------------
-- 5. Schedule recurring processing
-- ------------------------------------------------------------

DO $f24$
DECLARE
    existing_job RECORD;
BEGIN

    GRANT USAGE ON SCHEMA cron TO postgres;

    -- Remove an older job with the same name.
    FOR existing_job IN
        SELECT jobid
        FROM cron.job
        WHERE jobname = 'f24-deadline-notifications'
    LOOP
        PERFORM cron.unschedule(existing_job.jobid);
    END LOOP;

    -- Run every five minutes.
    PERFORM cron.schedule(
        'f24-deadline-notifications',
        '*/5 * * * *',
        'SELECT public.f24_process_deadline_notifications();'
    );

END;
$f24$;


-- ============================================================
-- END F24.2
-- ============================================================
