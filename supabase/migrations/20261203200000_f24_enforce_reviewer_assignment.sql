-- ============================================================
-- F24.1: Enforce reviewer assignments during approval
-- ============================================================
-- Administrators and leadership retain their existing access.
-- Ordinary reviewers must be actively assigned to the stage.
-- The original F16 approval logic is preserved.
-- ============================================================

-- 1. Preserve the existing F16 function under an internal name.

ALTER FUNCTION public.f16_record_approval_decision(
    UUID,
    UUID,
    TEXT,
    TEXT
)
RENAME TO f16_record_approval_decision_unchecked;


-- 2. Prevent authenticated clients from calling the original
-- function directly and bypassing the new authorization check.

REVOKE ALL ON FUNCTION
public.f16_record_approval_decision_unchecked(
    UUID,
    UUID,
    TEXT,
    TEXT
)
FROM PUBLIC, anon, authenticated;


-- 3. Recreate the public RPC as a secure authorization wrapper.

CREATE OR REPLACE FUNCTION public.f16_record_approval_decision(
    _request_id UUID,
    _stage_id UUID,
    _decision TEXT,
    _comment TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    actor_id UUID := auth.uid();
BEGIN

    IF actor_id IS NULL THEN
        RAISE EXCEPTION 'Authentication is required.';
    END IF;

    -- Administrators and leadership retain their existing access.

    IF EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = actor_id
          AND role IN (
              'admin'::public.app_role,
              'leadership'::public.app_role
          )
    ) THEN

        RETURN public.f16_record_approval_decision_unchecked(
            _request_id,
            _stage_id,
            _decision,
            _comment
        );

    END IF;

    -- All other callers must have the reviewer role.

    IF NOT EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = actor_id
          AND role = 'reviewer'::public.app_role
    ) THEN
        RAISE EXCEPTION
            'You are not authorized to make approval decisions.';
    END IF;

    -- Verify that the reviewer is actively assigned to this
    -- exact approval stage and its current queue.

    IF NOT EXISTS (
        SELECT 1
        FROM public.approval_stage_reviewer_assignments AS stage_assignment

        JOIN public.reviewer_queue_assignments AS queue_assignment
          ON queue_assignment.id = stage_assignment.queue_assignment_id

        JOIN public.approval_stage_tracking AS stage
          ON stage.id = stage_assignment.approval_stage_id

        WHERE stage_assignment.approval_stage_id = _stage_id
          AND stage_assignment.reviewer_user_id = actor_id
          AND stage_assignment.revoked_at IS NULL
          AND queue_assignment.reviewer_user_id = actor_id
          AND queue_assignment.is_active = TRUE
          AND queue_assignment.queue_id = stage.queue_id
          AND stage.request_id = _request_id
          AND stage.status = 'active'
    ) THEN
        RAISE EXCEPTION
            'You are not assigned to this approval stage.';
    END IF;

    -- Run the original F16 approval logic after authorization.

    RETURN public.f16_record_approval_decision_unchecked(
        _request_id,
        _stage_id,
        _decision,
        _comment
    );

END;
$$;


-- 4. Restrict access to the new public RPC.

REVOKE ALL ON FUNCTION public.f16_record_approval_decision(
    UUID,
    UUID,
    TEXT,
    TEXT
)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.f16_record_approval_decision(
    UUID,
    UUID,
    TEXT,
    TEXT
)
TO authenticated;


-- ============================================================
-- END F24.1 REVIEWER AUTHORIZATION
-- ============================================================