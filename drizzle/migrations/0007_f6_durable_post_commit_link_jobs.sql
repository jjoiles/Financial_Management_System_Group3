CREATE TABLE public.f6_link_jobs (
  request_id UUID PRIMARY KEY REFERENCES public.financial_requests(id) ON DELETE CASCADE,
  generation BIGINT NOT NULL DEFAULT 1,
  queued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at TIMESTAMPTZ,
  attempts INTEGER NOT NULL DEFAULT 0,
  next_attempt_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_error_code TEXT
);
REVOKE ALL ON public.f6_link_jobs FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.f6_link_jobs TO authenticated;
GRANT ALL ON public.f6_link_jobs TO service_role;
ALTER TABLE public.f6_link_jobs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "F6 pending jobs follow permitted requests" ON public.f6_link_jobs FOR SELECT TO authenticated
USING (EXISTS(SELECT 1 FROM public.financial_requests fr WHERE fr.id=f6_link_jobs.request_id));
CREATE INDEX f6_link_jobs_pending_idx ON public.f6_link_jobs(next_attempt_at,queued_at) WHERE completed_at IS NULL;

CREATE OR REPLACE FUNCTION public.f6_process_request_links(_request UUID)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE req public.financial_requests; other RECORD;
BEGIN
  SELECT * INTO req FROM public.financial_requests WHERE id=_request;
  IF NOT FOUND THEN RETURN; END IF;
  IF req.grant_number IS NOT NULL THEN
    FOR other IN SELECT id FROM public.financial_requests WHERE id<>req.id AND lower(grant_number)=lower(req.grant_number) ORDER BY id
    LOOP PERFORM public.f6_add_link(req.id,other.id,'same_grant',format('Same grant number %s.',req.grant_number)); END LOOP;
  END IF;
  IF req.university_program IS NOT NULL THEN
    FOR other IN SELECT id FROM public.financial_requests WHERE id<>req.id AND lower(university_program)=lower(req.university_program) ORDER BY id
    LOOP PERFORM public.f6_add_link(req.id,other.id,'same_program',format('Same university program %s.',req.university_program)); END LOOP;
  END IF;
  FOR other IN SELECT id FROM public.financial_requests WHERE id<>req.id AND user_id=req.user_id
    AND lower(department)=lower(req.department) AND funding_source=req.funding_source AND amount=req.amount
    AND status<>'rejected' AND created_at BETWEEN req.created_at-interval '7 days' AND req.created_at+interval '7 days' ORDER BY id
  LOOP PERFORM public.f6_add_link(req.id,other.id,'possible_duplicate','Same requester, department, funding source, and amount within 7 days.'); END LOOP;
END; $$;

CREATE OR REPLACE FUNCTION public.f6_link_related_requests()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE error_code TEXT;
BEGIN
  INSERT INTO public.f6_link_jobs(request_id) VALUES(NEW.id)
  ON CONFLICT(request_id) DO UPDATE SET generation=f6_link_jobs.generation+1,queued_at=now(),
    completed_at=NULL,attempts=0,next_attempt_at=now(),last_error_code=NULL;
  BEGIN
    PERFORM public.f6_process_request_links(NEW.id);
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS error_code=RETURNED_SQLSTATE;
    UPDATE public.f6_link_jobs SET last_error_code=error_code WHERE request_id=NEW.id;
    RAISE WARNING 'F6 linking retained for retry (SQLSTATE %).',error_code;
  END;
  RETURN NEW;
END; $$;

CREATE OR REPLACE FUNCTION public.f6_retry_link_jobs(_limit INTEGER DEFAULT 25)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE job RECORD; processed INTEGER:=0; completed INTEGER:=0; error_code TEXT;
BEGIN
  IF NOT (coalesce(auth.role(),'')='service_role' OR (auth.uid() IS NOT NULL
    AND public.has_role(auth.uid(),'admin'::public.app_role) AND coalesce(auth.jwt()->>'aal','')='aal2')) THEN
    RAISE EXCEPTION 'Link retry requires an authorized administrator with AAL2.' USING ERRCODE='42501';
  END IF;
  IF _limit IS NULL OR _limit<1 OR _limit>100 THEN RAISE EXCEPTION 'Retry batch must be between 1 and 100.' USING ERRCODE='22023'; END IF;
  FOR job IN SELECT request_id FROM public.f6_link_jobs WHERE completed_at IS NULL AND next_attempt_at<=now()
    ORDER BY queued_at,request_id LIMIT _limit FOR UPDATE SKIP LOCKED
  LOOP
    processed:=processed+1;
    BEGIN
      PERFORM public.f6_process_request_links(job.request_id);
      UPDATE public.f6_link_jobs SET completed_at=now(),attempts=attempts+1,last_error_code=NULL WHERE request_id=job.request_id;
      completed:=completed+1;
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS error_code=RETURNED_SQLSTATE;
      UPDATE public.f6_link_jobs SET attempts=attempts+1,last_error_code=error_code,
        next_attempt_at=now()+make_interval(secs=>least(300,5*(attempts+1))) WHERE request_id=job.request_id;
    END;
  END LOOP;
  RETURN jsonb_build_object('processed',processed,'completed',completed);
END; $$;

REVOKE ALL ON FUNCTION public.f6_process_request_links(UUID) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f6_link_related_requests() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f6_retry_link_jobs(INTEGER) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f6_retry_link_jobs(INTEGER) TO authenticated,service_role;