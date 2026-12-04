CREATE OR REPLACE FUNCTION public.f5_record_audit(_request UUID,_actor UUID,_event TEXT,_message TEXT,_metadata JSONB)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE audit_id UUID; owner_id UUID;
BEGIN
  SELECT user_id INTO STRICT owner_id FROM public.financial_requests WHERE id=_request;
  BEGIN
    INSERT INTO public.f5_audit_records(request_id,recipient_user_id,actor_user_id,event_type,message,metadata)
    VALUES(_request,owner_id,_actor,_event,_message,_metadata) RETURNING id INTO audit_id;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'Required audit evidence could not be retained; the change was not saved.' USING ERRCODE='PFA01';
  END;
  PERFORM public.f5_deliver_audit_record(audit_id);
END; $$;
REVOKE ALL ON FUNCTION public.f5_record_audit(UUID,UUID,TEXT,TEXT,JSONB) FROM PUBLIC,anon,authenticated;