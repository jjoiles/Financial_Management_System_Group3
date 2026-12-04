CREATE TABLE public.f5_audit_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id UUID NOT NULL,
  recipient_user_id UUID NOT NULL,
  actor_user_id UUID,
  event_type TEXT NOT NULL,
  message TEXT NOT NULL,
  metadata JSONB NOT NULL,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  delivered_at TIMESTAMPTZ,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error_code TEXT
);
REVOKE ALL ON public.f5_audit_records FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.f5_audit_records TO authenticated;
GRANT ALL ON public.f5_audit_records TO service_role;
ALTER TABLE public.f5_audit_records ENABLE ROW LEVEL SECURITY;
CREATE POLICY "F5 audit evidence follows permitted request activity" ON public.f5_audit_records
FOR SELECT TO authenticated USING (
  EXISTS (SELECT 1 FROM public.financial_requests parent WHERE parent.id = f5_audit_records.request_id)
  AND (event_type <> 'record_linked' OR CASE
    WHEN metadata->>'linkedRequestId' ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    THEN EXISTS (SELECT 1 FROM public.financial_requests linked WHERE linked.id = (f5_audit_records.metadata->>'linkedRequestId')::uuid)
    ELSE false END)
);
CREATE INDEX f5_audit_pending_idx ON public.f5_audit_records(occurred_at, id) WHERE delivered_at IS NULL;
CREATE INDEX f5_audit_request_idx ON public.f5_audit_records(request_id, occurred_at);
ALTER TABLE public.workflow_events ADD COLUMN audit_record_id UUID REFERENCES public.f5_audit_records(id);
CREATE UNIQUE INDEX workflow_events_audit_record_unique ON public.workflow_events(audit_record_id) WHERE audit_record_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.f5_deliver_audit_record(_id UUID)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE r public.f5_audit_records; error_code TEXT;
BEGIN
  SELECT * INTO r FROM public.f5_audit_records WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RETURN false; END IF;
  IF r.delivered_at IS NOT NULL THEN RETURN true; END IF;
  BEGIN
    INSERT INTO public.workflow_events(request_id,actor_user_id,event_type,message,metadata,created_at,audit_record_id)
    VALUES(r.request_id,r.actor_user_id,r.event_type,r.message,r.metadata,r.occurred_at,r.id)
    ON CONFLICT (audit_record_id) WHERE audit_record_id IS NOT NULL DO NOTHING;
    UPDATE public.f5_audit_records SET delivered_at=now(), attempts=attempts+1, last_error_code=NULL WHERE id=r.id;
    RETURN true;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS error_code = RETURNED_SQLSTATE;
    UPDATE public.f5_audit_records SET attempts=attempts+1,last_error_code=error_code WHERE id=r.id;
    RAISE WARNING 'F5 audit evidence retained for retry (SQLSTATE %).', error_code;
    RETURN false;
  END;
END; $$;

CREATE OR REPLACE FUNCTION public.f5_record_audit(_request UUID,_actor UUID,_event TEXT,_message TEXT,_metadata JSONB)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE audit_id UUID; owner_id UUID;
BEGIN
  SELECT user_id INTO STRICT owner_id FROM public.financial_requests WHERE id=_request;
  INSERT INTO public.f5_audit_records(request_id,recipient_user_id,actor_user_id,event_type,message,metadata)
  VALUES(_request,owner_id,_actor,_event,_message,_metadata) RETURNING id INTO audit_id;
  PERFORM public.f5_deliver_audit_record(audit_id);
END; $$;

CREATE OR REPLACE FUNCTION public.f5_retry_audit_records(_limit INTEGER DEFAULT 50)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE r RECORD; processed INTEGER:=0; delivered INTEGER:=0;
BEGIN
  IF NOT (coalesce(auth.role(),'')='service_role' OR
    (auth.uid() IS NOT NULL AND public.has_role(auth.uid(),'admin'::public.app_role)
      AND coalesce(auth.jwt()->>'aal','')='aal2')) THEN
    RAISE EXCEPTION 'Audit retry requires an authorized administrator with AAL2.' USING ERRCODE='42501';
  END IF;
  IF _limit IS NULL OR _limit < 1 OR _limit > 100 THEN
    RAISE EXCEPTION 'Retry batch must be between 1 and 100.' USING ERRCODE='22023';
  END IF;
  FOR r IN SELECT id FROM public.f5_audit_records WHERE delivered_at IS NULL
    ORDER BY occurred_at,id LIMIT _limit FOR UPDATE SKIP LOCKED
  LOOP
    processed:=processed+1;
    IF public.f5_deliver_audit_record(r.id) THEN delivered:=delivered+1; END IF;
  END LOOP;
  RETURN jsonb_build_object('processed',processed,'delivered',delivered);
END; $$;
REVOKE ALL ON FUNCTION public.f5_record_audit(UUID,UUID,TEXT,TEXT,JSONB) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f5_deliver_audit_record(UUID) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f5_retry_audit_records(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f5_retry_audit_records(INTEGER) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.f5_log_financial_request()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE actor UUID:=auth.uid(); old_json JSONB; new_json JSONB; field TEXT; changes JSONB:='{}'::jsonb;
BEGIN
  IF TG_OP='INSERT' THEN
    PERFORM public.f5_record_audit(NEW.id,actor,'request_created',
      format('Request %s created for $%s (%s funding).',NEW.request_number,to_char(NEW.amount,'FM999,999,990.00'),NEW.funding_source),
      jsonb_build_object('source','db_trigger','requestNumber',NEW.request_number,'status',NEW.status,'amount',NEW.amount,'fundingSource',NEW.funding_source,'routedTo',NEW.routed_to));
    RETURN NEW;
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    PERFORM public.f5_record_audit(NEW.id,actor,'status_changed',format('Status changed from %s to %s.',OLD.status,NEW.status),
      jsonb_build_object('source','db_trigger','from',OLD.status,'to',NEW.status));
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

CREATE OR REPLACE FUNCTION public.f5_log_request_attachment()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE rec public.request_attachments;
BEGIN
  IF TG_OP='DELETE' THEN rec:=OLD; ELSE rec:=NEW; END IF;
  IF TG_OP='DELETE' AND NOT EXISTS(SELECT 1 FROM public.financial_requests WHERE id=rec.request_id) THEN RETURN OLD; END IF;
  PERFORM public.f5_record_audit(rec.request_id,auth.uid(),CASE WHEN TG_OP='DELETE' THEN 'attachment_removed' ELSE 'attachment_added' END,
    format('%s %s.',CASE WHEN TG_OP='DELETE' THEN 'Removed' ELSE 'Attached' END,rec.file_name),
    jsonb_build_object('source','db_trigger','attachmentId',rec.id,'fileName',rec.file_name,'fileSize',rec.file_size,'contentType',rec.content_type));
  IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END; $$;

CREATE OR REPLACE FUNCTION public.f6_add_link(_a UUID,_b UUID,_type TEXT,_reason TEXT)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE linked RECORD;
BEGIN
  FOR linked IN WITH inserted AS (
    INSERT INTO public.request_links(request_id,linked_request_id,link_type,reason)
    VALUES(_a,_b,_type,_reason),(_b,_a,_type,_reason)
    ON CONFLICT ON CONSTRAINT request_links_unique DO NOTHING
    RETURNING request_id,linked_request_id,link_type,reason
  ) SELECT i.*,fr.request_number FROM inserted i JOIN public.financial_requests fr ON fr.id=i.linked_request_id
  LOOP
    PERFORM public.f5_record_audit(linked.request_id,NULL,'record_linked',format('Linked to %s: %s',linked.request_number,linked.reason),
      jsonb_build_object('source','db_trigger','linkedRequestId',linked.linked_request_id,'linkedRequestNumber',linked.request_number,'linkType',linked.link_type));
  END LOOP;
END; $$;
REVOKE ALL ON FUNCTION public.f5_log_financial_request() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f5_log_request_attachment() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f6_add_link(UUID,UUID,TEXT,TEXT) FROM PUBLIC,anon,authenticated;