-- F20 attachment authorization: existing-record assessment (U-5, plan section 5, G6)
--
-- READ-ONLY. Creates one session-temporary view, f20_attachment_assessment,
-- and changes nothing else: no INSERT, UPDATE, DELETE or DDL on any
-- persistent object.
--
-- NOT AUTHORIZED against any existing development or hosted database.
-- Running it outside a newly created disposable environment requires
-- separate project-owner authorization (U-6). In this repository it is
-- validated only against synthetic data by
-- verification/f20_attachment_authorization.sql.
--
-- Each row is a SIGNAL for human review, not a finding of misuse. Every
-- signal has legitimate explanations, listed in possible_explanations.
-- Findings must never be resolved by deleting attachment rows, Storage
-- objects or audit events, or by rewriting audit history (decision 4,
-- D1, D2, D17, D220); handling is decided under U-5.
--
-- Run as a role that can read every row (the table owner); RLS would
-- otherwise hide rows and produce an incomplete assessment.

CREATE OR REPLACE TEMP VIEW f20_attachment_assessment AS
WITH attachments AS (
    SELECT
        ra.id AS attachment_id,
        ra.request_id,
        ra.user_id AS uploader_id,
        ra.file_path,
        fr.user_id AS request_owner_id
    FROM public.request_attachments ra
    JOIN public.financial_requests fr ON fr.id = ra.request_id
)
SELECT
    'uploader_differs_from_request_owner'::TEXT AS signal,
    a.attachment_id,
    a.request_id,
    NULL::UUID AS event_id,
    'Attachment created through the cross-user defect; request ownership changed after upload (staff can change user_id, C-1; where the F13 audit migration is applied, look for a request_updated event recording a user_id change); seed, test or maintenance data'::TEXT AS possible_explanations
FROM attachments a
WHERE a.uploader_id IS DISTINCT FROM a.request_owner_id

UNION ALL

SELECT
    'path_outside_uploader_request_namespace',
    a.attachment_id,
    a.request_id,
    NULL::UUID,
    'Older application versions or fixtures; owner-run maintenance; metadata inserted directly'
FROM attachments a
WHERE NOT (
    array_length(string_to_array(a.file_path, '/'), 1) = 3
    AND split_part(a.file_path, '/', 1) = a.uploader_id::TEXT
    AND split_part(a.file_path, '/', 2) = a.request_id::TEXT
    AND split_part(a.file_path, '/', 3) <> ''
)

UNION ALL

SELECT
    'attachment_added_actor_differs_from_current_request_owner',
    CASE
        WHEN e.metadata ->> 'attachmentId' ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        THEN (e.metadata ->> 'attachmentId')::UUID
    END,
    e.request_id,
    e.id,
    'Request ownership changed after the event; historical staff use of the then-permitted policy; NULL actor from a session without auth.uid(); cross-user defect'
FROM public.workflow_events e
JOIN public.financial_requests fr ON fr.id = e.request_id
WHERE e.event_type = 'attachment_added'
  AND e.actor_user_id IS DISTINCT FROM fr.user_id

UNION ALL

SELECT
    'metadata_row_without_storage_object',
    a.attachment_id,
    a.request_id,
    NULL::UUID,
    'Storage object deleted separately; metadata inserted directly without an upload (accepted residual risk G8-c); fixture data'
FROM attachments a
WHERE NOT EXISTS (
    SELECT 1
    FROM storage.objects o
    WHERE o.bucket_id = 'request-attachments'
      AND o.name = a.file_path
)

UNION ALL

SELECT
    'storage_object_without_metadata_row',
    NULL::UUID,
    CASE
        WHEN split_part(o.name, '/', 2) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        THEN split_part(o.name, '/', 2)::UUID
    END,
    NULL::UUID,
    'Metadata insert failed after a successful upload (C-7); metadata row deleted separately; object uploaded directly'
FROM storage.objects o
WHERE o.bucket_id = 'request-attachments'
  AND NOT EXISTS (
      SELECT 1
      FROM public.request_attachments ra
      WHERE ra.file_path = o.name
  )

UNION ALL

SELECT
    'attachment_count_differs_from_rows',
    NULL::UUID,
    fr.id,
    NULL::UUID,
    'Client-supplied count kept after an upload or link failure; F4 suppressed an update error; legacy rows'
FROM public.financial_requests fr
WHERE COALESCE(
          CASE
              WHEN fr.metadata ->> 'attachmentCount' ~ '^[0-9]+$'
              THEN (fr.metadata ->> 'attachmentCount')::INTEGER
          END,
          0
      ) <> (
          SELECT count(*)::INTEGER
          FROM public.request_attachments ra
          WHERE ra.request_id = fr.id
      );
