CREATE OR REPLACE FUNCTION public.guard_financial_request_status()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER
SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE is_admin boolean;
BEGIN
  IF NEW.status IS NOT DISTINCT FROM OLD.status THEN RETURN NEW; END IF;
  IF auth.uid() IS NULL THEN
    IF COALESCE(auth.role(), '') = 'service_role' OR session_user IN ('postgres', 'supabase_admin') THEN RETURN NEW; END IF;
    RAISE EXCEPTION 'Authentication is required to change request status.' USING ERRCODE = '42501';
  END IF;
  is_admin := public.has_role(auth.uid(), 'admin'::public.app_role) IS TRUE;
  IF public.is_admin_or_reviewer(auth.uid()) IS NOT TRUE THEN
    RAISE EXCEPTION 'Not authorized to change request status.' USING ERRCODE = '42501';
  END IF;
  IF OLD.user_id = auth.uid() AND NOT is_admin THEN
    RAISE EXCEPTION 'Only administrators can review their own request.' USING ERRCODE = '42501';
  END IF;
  IF NOT (is_admin AND OLD.status = 'submitted'::public.request_status AND NEW.status = 'under_review'::public.request_status)
     AND COALESCE(auth.jwt() ->> 'aal', '') <> 'aal2' THEN
    RAISE EXCEPTION 'AAL2 authenticator verification is required for approval, rejection and completion.' USING ERRCODE = '42501';
  END IF;
  IF NOT (
    (OLD.status = 'submitted'::public.request_status AND NEW.status = 'under_review'::public.request_status)
    OR (OLD.status = 'under_review'::public.request_status AND NEW.status IN ('approved'::public.request_status, 'rejected'::public.request_status))
    OR (OLD.status IN ('approved'::public.request_status, 'rejected'::public.request_status) AND NEW.status = 'completed'::public.request_status)
  ) THEN
    RAISE EXCEPTION 'Status change is not allowed by the approval workflow.' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;
COMMENT ON FUNCTION public.guard_financial_request_status() IS 'Administrator-only self-review and AAL1 Start Review exemption; other status changes require AAL2 and valid transitions.';
REVOKE ALL ON FUNCTION public.guard_financial_request_status() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.f5_log_financial_request()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE actor UUID:=auth.uid(); old_json JSONB; new_json JSONB; field TEXT; changes JSONB:='{}'::jsonb; self_action boolean;
BEGIN
  IF TG_OP='INSERT' THEN
    PERFORM public.f5_record_audit(NEW.id,actor,'request_created',
      format('Request %s created for $%s (%s funding).',NEW.request_number,to_char(NEW.amount,'FM999,999,990.00'),NEW.funding_source),
      jsonb_build_object('source','db_trigger','requestNumber',NEW.request_number,'status',NEW.status,'amount',NEW.amount,'fundingSource',NEW.funding_source,'routedTo',NEW.routed_to));
    RETURN NEW;
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    self_action := actor IS NOT NULL AND actor=OLD.user_id;
    PERFORM public.f5_record_audit(NEW.id,actor,'status_changed',
      format('Status changed from %s to %s.%s',OLD.status,NEW.status,CASE WHEN self_action THEN ' Administrator self-action.' ELSE '' END),
      jsonb_build_object('source','db_trigger','from',OLD.status,'to',NEW.status,'actorUserId',actor,'selfAction',self_action));
  END IF;
  IF NEW.routed_to IS DISTINCT FROM OLD.routed_to THEN
    PERFORM public.f5_record_audit(NEW.id,actor,'routing_changed',format('Routing changed from %s to %s.',coalesce(OLD.routed_to,'none'),coalesce(NEW.routed_to,'none')),
      jsonb_build_object('source','db_trigger','from',OLD.routed_to,'to',NEW.routed_to));
  END IF;
  old_json:=to_jsonb(OLD); new_json:=to_jsonb(NEW);
  FOREACH field IN ARRAY public.f5_tracked_fields() LOOP
    IF old_json->field IS DISTINCT FROM new_json->field THEN
      IF field='description' THEN changes:=changes||jsonb_build_object(field,jsonb_build_object('changed',true));
      ELSE changes:=changes||jsonb_build_object(field,jsonb_build_object('from',old_json->field,'to',new_json->field)); END IF;
    END IF;
  END LOOP;
  IF changes<>'{}'::jsonb THEN
    PERFORM public.f5_record_audit(NEW.id,actor,'request_updated',format('Updated %s.',array_to_string(ARRAY(SELECT jsonb_object_keys(changes)),', ')),
      jsonb_build_object('source','db_trigger','changes',changes));
  END IF;
  RETURN NEW;
END; $$;