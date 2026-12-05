CREATE FUNCTION public.guard_financial_request_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
  IF NEW.status IS NOT DISTINCT FROM OLD.status THEN
    RETURN NEW;
  END IF;

  -- Privileged maintenance without a user JWT remains available; browser/API
  -- callers have auth.uid() and must pass every end-user workflow check.
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF COALESCE(auth.jwt() ->> 'aal', '') <> 'aal2' THEN
    RAISE EXCEPTION 'AAL2 authenticator verification is required to change request status.'
      USING ERRCODE = '42501';
  END IF;

  IF public.is_admin_or_reviewer(auth.uid()) IS NOT TRUE THEN
    RAISE EXCEPTION 'Not authorized to change request status.'
      USING ERRCODE = '42501';
  END IF;

  IF OLD.user_id = auth.uid() THEN
    RAISE EXCEPTION 'You cannot review your own request. Another administrator must change its status.'
      USING ERRCODE = '42501';
  END IF;

  IF NOT (
    (OLD.status = 'submitted'::public.request_status AND NEW.status = 'under_review'::public.request_status)
    OR (OLD.status = 'under_review'::public.request_status AND NEW.status IN ('approved'::public.request_status, 'rejected'::public.request_status))
    OR (OLD.status IN ('approved'::public.request_status, 'rejected'::public.request_status) AND NEW.status = 'completed'::public.request_status)
  ) THEN
    RAISE EXCEPTION 'Status change is not allowed by the approval workflow.'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.guard_financial_request_status() IS
  'Enforces AAL2, reviewer authorization, independent review, and valid financial-request status transitions.';

REVOKE ALL ON FUNCTION public.guard_financial_request_status() FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER guard_financial_request_status
BEFORE UPDATE OF status ON public.financial_requests
FOR EACH ROW EXECUTE FUNCTION public.guard_financial_request_status();