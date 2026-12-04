-- ============================================================
-- F24.1: Reviewer Queue and Approval Stage Assignments
-- ============================================================
-- Builds on F8 routing, F16 stage tracking, and F21 RBAC.
--
-- IMPORTANT:
-- Does not modify approval_stage_tracking history.
-- Reviewer assignments are maintained separately.
-- Only administrators can manage assignments.
-- ============================================================


-- ============================================================
-- 1. Reviewer-to-queue assignments
-- ============================================================

CREATE TABLE public.reviewer_queue_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    queue_id TEXT NOT NULL CHECK (
        queue_id IN (
            'department_budget',
            'research_admin',
            'provost_finance',
            'sponsored_programs',
            'dean_office',
            'cfo_office'
        )
    ),

    reviewer_user_id UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    assigned_by UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    deactivated_at TIMESTAMPTZ,

    deactivated_by UUID
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    CONSTRAINT reviewer_queue_assignment_state_check
        CHECK (
            (
                is_active = TRUE
                AND deactivated_at IS NULL
                AND deactivated_by IS NULL
            )
            OR
            (
                is_active = FALSE
                AND deactivated_at IS NOT NULL
                AND deactivated_by IS NOT NULL
            )
        )
);


CREATE UNIQUE INDEX reviewer_queue_active_assignment_unique
ON public.reviewer_queue_assignments (
    queue_id,
    reviewer_user_id
)
WHERE is_active = TRUE;


CREATE INDEX reviewer_queue_reviewer_lookup
ON public.reviewer_queue_assignments (
    reviewer_user_id,
    is_active
);


-- ============================================================
-- 2. Snapshot assignments for individual approval stages
-- ============================================================

CREATE TABLE public.approval_stage_reviewer_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    approval_stage_id UUID NOT NULL
        REFERENCES public.approval_stage_tracking(id)
        ON DELETE CASCADE,

    reviewer_user_id UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    queue_assignment_id UUID NOT NULL
        REFERENCES public.reviewer_queue_assignments(id)
        ON DELETE RESTRICT,

    assigned_by UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    revoked_at TIMESTAMPTZ,

    revoked_by UUID
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    CONSTRAINT stage_reviewer_revocation_check
        CHECK (
            (revoked_at IS NULL AND revoked_by IS NULL)
            OR
            (revoked_at IS NOT NULL AND revoked_by IS NOT NULL)
        )
);


CREATE UNIQUE INDEX stage_reviewer_active_assignment_unique
ON public.approval_stage_reviewer_assignments (
    approval_stage_id,
    reviewer_user_id
)
WHERE revoked_at IS NULL;


CREATE INDEX stage_reviewer_user_lookup
ON public.approval_stage_reviewer_assignments (
    reviewer_user_id,
    assigned_at DESC
);


-- ============================================================
-- 3. Row-level security
-- ============================================================

ALTER TABLE public.reviewer_queue_assignments
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.approval_stage_reviewer_assignments
ENABLE ROW LEVEL SECURITY;


REVOKE ALL ON public.reviewer_queue_assignments
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON public.approval_stage_reviewer_assignments
FROM PUBLIC, anon, authenticated;


GRANT SELECT ON public.reviewer_queue_assignments
TO authenticated;

GRANT SELECT ON public.approval_stage_reviewer_assignments
TO authenticated;


CREATE POLICY "F24 reviewers view own queue assignments"
ON public.reviewer_queue_assignments
FOR SELECT
TO authenticated
USING (
    reviewer_user_id = auth.uid()
    OR public.has_role(
        auth.uid(),
        'admin'::public.app_role
    )
);


CREATE POLICY "F24 reviewers view own stage assignments"
ON public.approval_stage_reviewer_assignments
FOR SELECT
TO authenticated
USING (
    reviewer_user_id = auth.uid()
    OR public.has_role(
        auth.uid(),
        'admin'::public.app_role
    )
);


-- ============================================================
-- 4. Automatically snapshot queue assignments onto new stages
-- ============================================================

CREATE OR REPLACE FUNCTION public.f24_snapshot_stage_reviewers()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    INSERT INTO public.approval_stage_reviewer_assignments (
        approval_stage_id,
        reviewer_user_id,
        queue_assignment_id,
        assigned_by
    )
    SELECT
        NEW.id,
        assignment.reviewer_user_id,
        assignment.id,
        assignment.assigned_by
    FROM public.reviewer_queue_assignments assignment
    WHERE assignment.queue_id = NEW.queue_id
      AND assignment.is_active = TRUE

    ON CONFLICT (
        approval_stage_id,
        reviewer_user_id
    )
    WHERE revoked_at IS NULL
    DO NOTHING;

    RETURN NEW;

END;
$$;


REVOKE ALL ON FUNCTION public.f24_snapshot_stage_reviewers()
FROM PUBLIC, anon, authenticated;


CREATE TRIGGER f24_snapshot_reviewers_after_stage_insert
AFTER INSERT ON public.approval_stage_tracking
FOR EACH ROW
EXECUTE FUNCTION public.f24_snapshot_stage_reviewers();


-- ============================================================
-- 5. Keep active stages synchronized with queue assignments
-- ============================================================

CREATE OR REPLACE FUNCTION public.f24_sync_stage_reviewer_assignments()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN

    IF NEW.is_active = TRUE THEN

        INSERT INTO public.approval_stage_reviewer_assignments (
            approval_stage_id,
            reviewer_user_id,
            queue_assignment_id,
            assigned_by
        )
        SELECT
            stage.id,
            NEW.reviewer_user_id,
            NEW.id,
            NEW.assigned_by
        FROM public.approval_stage_tracking stage
        WHERE stage.queue_id = NEW.queue_id
          AND stage.status = 'active'

        ON CONFLICT (
            approval_stage_id,
            reviewer_user_id
        )
        WHERE revoked_at IS NULL
        DO NOTHING;

    ELSE

        UPDATE public.approval_stage_reviewer_assignments assignment
        SET
            revoked_at = COALESCE(assignment.revoked_at, now()),
            revoked_by = COALESCE(assignment.revoked_by, NEW.deactivated_by)
        FROM public.approval_stage_tracking stage
        WHERE assignment.approval_stage_id = stage.id
          AND assignment.queue_assignment_id = NEW.id
          AND assignment.revoked_at IS NULL
          AND stage.status = 'active';

    END IF;

    RETURN NEW;

END;
$$;


REVOKE ALL ON FUNCTION public.f24_sync_stage_reviewer_assignments()
FROM PUBLIC, anon, authenticated;


CREATE TRIGGER f24_sync_reviewers_after_queue_assignment
AFTER INSERT OR UPDATE OF is_active
ON public.reviewer_queue_assignments
FOR EACH ROW
EXECUTE FUNCTION public.f24_sync_stage_reviewer_assignments();


-- ============================================================
-- 6. Administrator-only assignment management
-- ============================================================

CREATE OR REPLACE FUNCTION public.f24_set_reviewer_queue_assignment(
    _queue_id TEXT,
    _reviewer_user_id UUID,
    _is_active BOOLEAN DEFAULT TRUE
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    actor_id UUID := auth.uid();
    assignment_id UUID;
BEGIN

    IF actor_id IS NULL
       OR public.has_role(
           actor_id,
           'admin'::public.app_role
       ) IS NOT TRUE
    THEN
        RAISE EXCEPTION 'Administrator access required.'
            USING ERRCODE = '42501';
    END IF;


    IF _queue_id IS NULL OR _queue_id NOT IN (
        'department_budget',
        'research_admin',
        'provost_finance',
        'sponsored_programs',
        'dean_office',
        'cfo_office'
    ) THEN
        RAISE EXCEPTION 'Invalid approval queue.';
    END IF;


    IF _reviewer_user_id IS NULL OR _is_active IS NULL THEN
        RAISE EXCEPTION 'Reviewer and assignment status are required.';
    END IF;


    IF _is_active THEN

        IF NOT EXISTS (
            SELECT 1
            FROM public.user_roles
            WHERE user_id = _reviewer_user_id
              AND role = 'reviewer'::public.app_role
        ) THEN
            RAISE EXCEPTION 'The selected user does not have the reviewer role.';
        END IF;


        INSERT INTO public.reviewer_queue_assignments (
            queue_id,
            reviewer_user_id,
            assigned_by
        )
        VALUES (
            _queue_id,
            _reviewer_user_id,
            actor_id
        )

        ON CONFLICT (
            queue_id,
            reviewer_user_id
        )
        WHERE is_active = TRUE

        DO UPDATE SET
            assigned_by = EXCLUDED.assigned_by

        RETURNING id INTO assignment_id;

    ELSE

        UPDATE public.reviewer_queue_assignments
        SET
            is_active = FALSE,
            deactivated_at = now(),
            deactivated_by = actor_id
        WHERE queue_id = _queue_id
          AND reviewer_user_id = _reviewer_user_id
          AND is_active = TRUE
        RETURNING id INTO assignment_id;

    END IF;

    RETURN assignment_id;

END;
$$;


REVOKE ALL ON FUNCTION public.f24_set_reviewer_queue_assignment(
    TEXT,
    UUID,
    BOOLEAN
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.f24_set_reviewer_queue_assignment(
    TEXT,
    UUID,
    BOOLEAN
)
TO authenticated;


-- ============================================================
-- END F24.1
-- ============================================================