-- ============================================================
-- F24.3: Power Automate email delivery outbox
-- ============================================================
-- Converts in-app F24 notifications into one email-delivery
-- attempt per notification. pg_net performs async HTTPS POSTs.
-- The Power Automate URL is read only from Supabase Vault.
--
-- Delivery status "accepted" means the HTTP trigger accepted the
-- request; it does not prove the downstream mailbox delivery.
-- Ambiguous/failed HTTP requests are not retried automatically
-- to avoid sending duplicate email.
-- ============================================================

CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

DO $f24$
BEGIN
    IF pg_catalog.to_regclass('vault.decrypted_secrets') IS NULL THEN
        RAISE EXCEPTION
            'F24 email delivery requires Supabase Vault (vault.decrypted_secrets).';
    END IF;

    IF pg_catalog.to_regclass('net._http_response') IS NULL
       OR pg_catalog.to_regprocedure(
           'net.http_post(text,jsonb,jsonb,jsonb,integer)'
       ) IS NULL
    THEN
        RAISE EXCEPTION
            'F24 email delivery requires pg_net with net.http_post and net._http_response.';
    END IF;

    IF pg_catalog.to_regclass('cron.job') IS NULL THEN
        RAISE EXCEPTION
            'F24 email delivery requires pg_cron.';
    END IF;
END;
$f24$;

GRANT USAGE ON SCHEMA vault, net, cron TO postgres;


-- ------------------------------------------------------------
-- 1. Private email outbox and delivery audit
-- ------------------------------------------------------------

CREATE TABLE public.f24_email_outbox (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    notification_id UUID NOT NULL UNIQUE
        REFERENCES public.f24_notifications(id)
        ON DELETE CASCADE,

    recipient_email TEXT,

    payload JSONB NOT NULL,

    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            status IN (
                'pending',
                'submitted',
                'accepted',
                'failed',
                'skipped'
            )
        ),

    http_request_id BIGINT UNIQUE,

    attempts INTEGER NOT NULL DEFAULT 0
        CHECK (attempts >= 0),

    last_attempt_at TIMESTAMPTZ,

    response_received_at TIMESTAMPTZ,

    http_status INTEGER,

    last_error TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX f24_email_outbox_status_idx
ON public.f24_email_outbox(status, created_at)
WHERE status IN ('pending', 'submitted');


ALTER TABLE public.f24_email_outbox
ENABLE ROW LEVEL SECURITY;

-- Email addresses and delivery payloads must never be exposed
-- through the client Data API.
REVOKE ALL ON public.f24_email_outbox
FROM PUBLIC, anon, authenticated, service_role;


-- ------------------------------------------------------------
-- 2. Queue and dispatch F24 email notifications
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.f24_dispatch_email_notifications()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    flow_url TEXT;
    app_base_url TEXT;
    outbox_row RECORD;
    request_id BIGINT;
    request_headers JSONB;
    enqueued_count INTEGER := 0;
    dispatched_count INTEGER := 0;
    accepted_count INTEGER := 0;
    failed_count INTEGER := 0;
    pending_count INTEGER := 0;
BEGIN
    -- Queue one outbox row per existing in-app notification.
    -- The notification_id unique constraint prevents duplicates.
    SELECT NULLIF(pg_catalog.btrim(decrypted_secret), '')
    INTO flow_url
    FROM vault.decrypted_secrets
    WHERE name = 'f24_power_automate_flow_url'
    LIMIT 1;

    SELECT NULLIF(pg_catalog.rtrim(decrypted_secret, '/'), '')
    INTO app_base_url
    FROM vault.decrypted_secrets
    WHERE name = 'f24_app_base_url'
    LIMIT 1;

    INSERT INTO public.f24_email_outbox (
        notification_id,
        recipient_email,
        payload,
        status
    )
    SELECT
        notification.id,
        auth_user.email,
        pg_catalog.jsonb_build_object(
            'schemaVersion', 1,
            'event',
                CASE notification.notification_type
                    WHEN 'reminder' THEN 'approval.deadline_reminder'
                    ELSE 'approval.overdue_escalation'
                END,
            'notificationId', notification.id,
            'notificationType', notification.notification_type,
            'requestId', notification.request_id,
            'requestNumber', notification.request_number,
            'approvalStageId', notification.approval_stage_id,
            'stageName', notification.stage_name,
            'queueId', notification.queue_id,
            'deadlineAt', notification.deadline_at,
            'recipient', pg_catalog.jsonb_build_object(
                'userId', notification.recipient_user_id,
                'email', auth_user.email
            ),
            'title', notification.title,
            'message', notification.message,
            'appUrl',
                CASE
                    WHEN app_base_url IS NULL THEN NULL
                    ELSE app_base_url
                        || '/requests?request='
                        || notification.request_id::TEXT
                END
        ),
        CASE
            WHEN auth_user.email IS NULL
              OR pg_catalog.btrim(auth_user.email) = ''
            THEN 'skipped'
            ELSE 'pending'
        END
    FROM public.f24_notifications notification
    LEFT JOIN auth.users auth_user
      ON auth_user.id = notification.recipient_user_id
    ON CONFLICT (notification_id) DO NOTHING;

    GET DIAGNOSTICS enqueued_count = ROW_COUNT;


    -- Resolve asynchronous HTTP results from prior dispatches.
    -- No automatic retry is performed for failed/ambiguous requests:
    -- a remote flow may have accepted an email even if its response
    -- was lost, and retrying could duplicate the email.
    UPDATE public.f24_email_outbox outbox
    SET
        status = CASE
            WHEN response.error_msg IS NULL
             AND response.status_code >= 200
             AND response.status_code < 300
            THEN 'accepted'
            ELSE 'failed'
        END,
        http_status = response.status_code,
        last_error = CASE
            WHEN response.error_msg IS NOT NULL
            THEN pg_catalog.left(response.error_msg, 1000)
            WHEN response.status_code IS NULL
              OR response.status_code < 200
              OR response.status_code >= 300
            THEN pg_catalog.format(
                'Power Automate returned HTTP %s.',
                COALESCE(response.status_code::TEXT, 'unknown')
            )
            ELSE NULL
        END,
        response_received_at = response.created,
        updated_at = pg_catalog.now()
    FROM net._http_response response
    WHERE outbox.http_request_id = response.id
      AND outbox.status = 'submitted';


    -- No endpoint configured yet: leave queued rows pending.
    IF flow_url IS NULL THEN
        SELECT pg_catalog.count(*)
        INTO pending_count
        FROM public.f24_email_outbox
        WHERE status = 'pending';

        RETURN pg_catalog.jsonb_build_object(
            'configured', FALSE,
            'reason', 'Vault secret f24_power_automate_flow_url is not configured.',
            'newOutboxRows', enqueued_count,
            'pending', pending_count,
            'dispatched', 0
        );
    END IF;

    IF pg_catalog.lower(flow_url) NOT LIKE 'https://%' THEN
        RETURN pg_catalog.jsonb_build_object(
            'configured', FALSE,
            'reason', 'The F24 Power Automate endpoint must use HTTPS.',
            'newOutboxRows', enqueued_count,
            'dispatched', 0
        );
    END IF;


    -- Dispatch a bounded batch. Each notification is sent once.
    FOR outbox_row IN
        SELECT id, notification_id, payload
        FROM public.f24_email_outbox
        WHERE status = 'pending'
          AND recipient_email IS NOT NULL
        ORDER BY created_at, id
        LIMIT 50
        FOR UPDATE SKIP LOCKED
    LOOP
        request_headers := pg_catalog.jsonb_build_object(
            'Content-Type', 'application/json',
            'x-finreq-idempotency-key', outbox_row.notification_id::TEXT,
            'x-finreq-schema-version', '1'
        );

        BEGIN
            request_id := net.http_post(
                url := flow_url,
                body := outbox_row.payload,
                headers := request_headers,
                timeout_milliseconds := 10000
            );

            UPDATE public.f24_email_outbox
            SET
                status = 'submitted',
                http_request_id = request_id,
                attempts = attempts + 1,
                last_attempt_at = pg_catalog.now(),
                last_error = NULL,
                updated_at = pg_catalog.now()
            WHERE id = outbox_row.id;

            dispatched_count := dispatched_count + 1;

        EXCEPTION WHEN OTHERS THEN
            UPDATE public.f24_email_outbox
            SET
                status = 'failed',
                attempts = attempts + 1,
                last_attempt_at = pg_catalog.now(),
                last_error = pg_catalog.left(SQLERRM, 1000),
                updated_at = pg_catalog.now()
            WHERE id = outbox_row.id;

            failed_count := failed_count + 1;
        END;
    END LOOP;


    SELECT
        COUNT(*) FILTER (WHERE status = 'accepted'),
        COUNT(*) FILTER (WHERE status = 'failed'),
        COUNT(*) FILTER (WHERE status = 'pending')
    INTO accepted_count, failed_count, pending_count
    FROM public.f24_email_outbox;

    RETURN pg_catalog.jsonb_build_object(
        'configured', TRUE,
        'newOutboxRows', enqueued_count,
        'dispatched', dispatched_count,
        'accepted', accepted_count,
        'failed', failed_count,
        'pending', pending_count,
        'processedAt', pg_catalog.now()
    );
END;
$$;


REVOKE ALL
ON FUNCTION public.f24_dispatch_email_notifications()
FROM PUBLIC, anon, authenticated, service_role;


-- ------------------------------------------------------------
-- 3. Schedule outbox dispatch once per minute
-- ------------------------------------------------------------

DO $f24$
DECLARE
    existing_job RECORD;
BEGIN
    FOR existing_job IN
        SELECT jobid
        FROM cron.job
        WHERE jobname = 'f24-email-outbox-dispatch'
    LOOP
        PERFORM cron.unschedule(existing_job.jobid);
    END LOOP;

    PERFORM cron.schedule(
        'f24-email-outbox-dispatch',
        '* * * * *',
        'SELECT public.f24_dispatch_email_notifications();'
    );
END;
$f24$;


-- ============================================================
-- END F24.3
-- ============================================================
