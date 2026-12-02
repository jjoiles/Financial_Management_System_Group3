-- ============================================================
-- F20: ATTACHMENT AUTHORIZATION REMEDIATION (Approach A)
-- ============================================================
--
-- Remediates the reproduced cross-user attachment insertion defect:
-- the previous INSERT policy checked only auth.uid() = user_id and never
-- the referenced request, so a user could attach metadata to another
-- user's request, which made F4 rewrite that request's metadata and W2
-- write an attachment_added event into its history.
--
-- Records:
--   docs/F20_Security_Finding_Cross_User_Attachment_Insert.md
--   docs/F20_Attachment_Authorization_Decision_Record.md   (AA-1 to AA-8; U-7 closed)
--   docs/F20_Attachment_Authorization_Implementation_Plan.md (G1 to G4, G6, G7; G8-c)
--
-- request_attachments and the request-attachments Storage bucket now
-- enforce the same rules:
--   * the caller is the uploader (user_id = auth.uid());
--   * uploads only to the caller's own request (AA-1);
--   * the path is exactly {caller}/{request}/{file} (G2);
--   * visibility follows access to the parent request, which keeps the
--     existing broad staff visibility through the financial_requests
--     SELECT policy (AA-2, AA-8);
--   * deletion only by the uploader while they can access the parent
--     request; no administrator deletion of other users' attachments
--     while U-3 is unresolved (AA-3, G1);
--   * no in-place overwrite or replacement of Storage objects (G3).
-- Table privileges on request_attachments are narrowed (G4, G7).
--
-- Every policy is dropped before it is created, so the migration can be
-- reapplied in a disposable verification database without error.
--
-- Not changed: the F4 and W2 triggers, financial_requests,
-- workflow_events and every service_role privilege. RLS does not
-- constrain service_role, the table owner or superusers, and a metadata
-- row without a Storage object remains possible on the caller's own
-- request (accepted residual risks, plan section 3.3 and G8-c).
-- ============================================================

-- ------------------------------------------------------------
-- 1. request_attachments policies
-- ------------------------------------------------------------

DROP POLICY IF EXISTS "Users can add attachments to own requests"
ON public.request_attachments;

DROP POLICY IF EXISTS "Users can view permitted attachments"
ON public.request_attachments;

DROP POLICY IF EXISTS "Users can remove own attachments"
ON public.request_attachments;

-- AA-1 and G2: the caller is the uploader, owns the referenced request
-- (ownership, not visibility, so staff cannot attach to other users'
-- requests), and file_path is exactly {caller}/{request_id}/{file}.
DROP POLICY IF EXISTS "Users can attach files to their own requests"
ON public.request_attachments;

CREATE POLICY "Users can attach files to their own requests"
ON public.request_attachments
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id = request_attachments.request_id
          AND fr.user_id = auth.uid()
    )
    AND array_length(string_to_array(file_path, '/'), 1) = 3
    AND split_part(file_path, '/', 1) = auth.uid()::TEXT
    AND split_part(file_path, '/', 2) = request_id::TEXT
    AND split_part(file_path, '/', 3) <> ''
);

-- AA-2 and AA-8: visible when the caller can view the parent request under
-- the financial_requests SELECT policy (owner, or admin, reviewer and
-- leadership through f16_is_admin_or_reviewer()). Uploading grants nothing
-- by itself.
DROP POLICY IF EXISTS "Users can view attachments on requests they can view"
ON public.request_attachments;

CREATE POLICY "Users can view attachments on requests they can view"
ON public.request_attachments
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id = request_attachments.request_id
    )
);

-- AA-3 and G1: only the uploader, and only while they can view the parent
-- request. No administrator branch until U-3 is resolved.
DROP POLICY IF EXISTS "Uploaders can remove attachments on requests they can view"
ON public.request_attachments;

CREATE POLICY "Uploaders can remove attachments on requests they can view"
ON public.request_attachments
FOR DELETE
TO authenticated
USING (
    user_id = auth.uid()
    AND EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id = request_attachments.request_id
    )
);

-- No UPDATE policy: attachments are not edited in place (G3).
-- AA-4 initial-submission timing is enforced at the application level;
-- database enforcement remains unresolved (U-4).

-- ------------------------------------------------------------
-- 2. request_attachments privileges (G4, G7)
-- ------------------------------------------------------------
-- authenticated keeps INSERT (upload), SELECT (request-list attachment
-- count) and DELETE (AA-3 uploader deletion); each is governed by the
-- policies above. anon has no policy, so it keeps no privilege.
-- service_role and the owner are unchanged.

REVOKE UPDATE, TRUNCATE, TRIGGER, REFERENCES
ON TABLE public.request_attachments
FROM authenticated;

REVOKE SELECT, INSERT, UPDATE, DELETE, TRUNCATE, TRIGGER, REFERENCES
ON TABLE public.request_attachments
FROM anon;

-- MAINTAIN exists from PostgreSQL 17; earlier servers have nothing to revoke.
DO $$
BEGIN
    IF pg_catalog.current_setting('server_version_num')::INTEGER >= 170000 THEN
        EXECUTE 'REVOKE MAINTAIN ON TABLE public.request_attachments FROM anon, authenticated';
    END IF;
END;
$$;

-- ------------------------------------------------------------
-- 3. Storage policies for the request-attachments bucket
-- ------------------------------------------------------------
-- Same three facts as the metadata INSERT policy: the caller is the
-- uploader (first segment), the request (second segment) belongs to the
-- caller for uploads, and the name is exactly {caller}/{request}/{file}.

DROP POLICY IF EXISTS "Users can view permitted request files"
ON storage.objects;

DROP POLICY IF EXISTS "Users can upload own request files"
ON storage.objects;

DROP POLICY IF EXISTS "Users can update own request files"
ON storage.objects;

DROP POLICY IF EXISTS "Users can delete own request files"
ON storage.objects;

DROP POLICY IF EXISTS "Users can upload attachment files to their own requests"
ON storage.objects;

CREATE POLICY "Users can upload attachment files to their own requests"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'request-attachments'
    AND array_length(string_to_array(name, '/'), 1) = 3
    AND split_part(name, '/', 1) = auth.uid()::TEXT
    AND split_part(name, '/', 3) <> ''
    AND EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id::TEXT = split_part(name, '/', 2)
          AND fr.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS "Users can read attachment files on requests they can view"
ON storage.objects;

CREATE POLICY "Users can read attachment files on requests they can view"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'request-attachments'
    AND array_length(string_to_array(name, '/'), 1) = 3
    AND EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id::TEXT = split_part(name, '/', 2)
    )
);

DROP POLICY IF EXISTS "Uploaders can delete attachment files on requests they can view"
ON storage.objects;

CREATE POLICY "Uploaders can delete attachment files on requests they can view"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'request-attachments'
    AND array_length(string_to_array(name, '/'), 1) = 3
    AND split_part(name, '/', 1) = auth.uid()::TEXT
    AND EXISTS (
        SELECT 1
        FROM public.financial_requests fr
        WHERE fr.id::TEXT = split_part(name, '/', 2)
    )
);

-- No UPDATE policy for this bucket: in-place overwrite and replacement are
-- disabled (G3). Whether initial-submission timing is enforced in the
-- database remains open (U-4).

-- ============================================================
-- END F20 ATTACHMENT AUTHORIZATION REMEDIATION
-- ============================================================
