BEGIN;

SELECT plan(31);

-- ------------------------------------------------------------
-- 1. Schema and permission checks
-- ------------------------------------------------------------

SELECT ok(to_regclass('public.reviewer_queue_assignments') IS NOT NULL,
  'Reviewer queue assignments table exists');

SELECT ok(to_regclass('public.approval_stage_reviewer_assignments') IS NOT NULL,
  'Approval stage reviewer assignments table exists');

SELECT ok(to_regclass('public.f24_notification_events') IS NOT NULL,
  'F24 notification event audit table exists');

SELECT ok(to_regclass('public.f24_notifications') IS NOT NULL,
  'F24 recipient notification table exists');

SELECT ok(to_regclass('public.f24_email_outbox') IS NOT NULL,
  'F24 email outbox table exists');

SELECT ok(
  has_table_privilege('authenticated', 'public.f24_notifications', 'SELECT'),
  'Authenticated users may read notifications subject to RLS'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.f24_email_outbox', 'SELECT'),
  'Authenticated users cannot read the private email outbox'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.f24_process_deadline_notifications()',
    'EXECUTE'
  ),
  'Authenticated users cannot invoke the scheduled notification processor'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.f24_dispatch_email_notifications()',
    'EXECUTE'
  ),
  'Authenticated users cannot invoke the email dispatcher'
);


-- ------------------------------------------------------------
-- 2. Create isolated test identities and roles
-- ------------------------------------------------------------

INSERT INTO auth.users (
  id,
  aud,
  role,
  email,
  encrypted_password,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
VALUES
  (
    'f2424242-4242-4242-8242-424242424241',
    'authenticated',
    'authenticated',
    'f24-admin@howard.edu',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"F24 Admin"}'::jsonb,
    now(),
    now()
  ),
  (
    'f2424242-4242-4242-8242-424242424242',
    'authenticated',
    'authenticated',
    'f24-assigned-reviewer@howard.edu',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"F24 Assigned Reviewer"}'::jsonb,
    now(),
    now()
  ),
  (
    'f2424242-4242-4242-8242-424242424243',
    'authenticated',
    'authenticated',
    'f24-unassigned-reviewer@howard.edu',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"F24 Unassigned Reviewer"}'::jsonb,
    now(),
    now()
  ),
  (
    'f2424242-4242-4242-8242-424242424244',
    'authenticated',
    'authenticated',
    'f24-requester@howard.edu',
    '',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"F24 Requester"}'::jsonb,
    now(),
    now()
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_roles (user_id, role)
VALUES
  ('f2424242-4242-4242-8242-424242424241', 'admin'),
  ('f2424242-4242-4242-8242-424242424242', 'reviewer'),
  ('f2424242-4242-4242-8242-424242424243', 'reviewer'),
  ('f2424242-4242-4242-8242-424242424244', 'requester')
ON CONFLICT DO NOTHING;


-- ------------------------------------------------------------
-- 3. Administrator assigns the reviewer to a queue
-- ------------------------------------------------------------

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424241',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424241","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT lives_ok(
  $$SELECT public.f24_set_reviewer_queue_assignment(
      'department_budget',
      'f2424242-4242-4242-8242-424242424242',
      TRUE
  )$$,
  'An administrator can assign a reviewer to an approval queue'
);

RESET ROLE;


-- ------------------------------------------------------------
-- 4. Create requests and start their initial approval stages
-- ------------------------------------------------------------

INSERT INTO public.financial_requests (
  id,
  request_number,
  user_id,
  title,
  requester_email,
  department,
  funding_source,
  amount,
  needed_by,
  priority,
  description,
  status,
  routed_to,
  metadata
)
VALUES
  (
    'a2424242-4242-4242-8242-424242424241',
    'FR-F24-APPROVAL-TEST',
    'f2424242-4242-4242-8242-424242424244',
    'F24 reviewer authorization test',
    'f24-requester@howard.edu',
    'Computer Science',
    'department',
    500,
    '2027-01-15',
    'medium',
    'Temporary F24 database test request',
    'submitted',
    'Department Budget',
    '{"routing":{"primaryQueue":"department_budget","primaryLabel":"Department Budget","approvalChain":[{"step":1,"queue":"department_budget","label":"Department Budget"}]}}'::jsonb
  ),
  (
    'a2424242-4242-4242-8242-424242424242',
    'FR-F24-REMINDER-TEST',
    'f2424242-4242-4242-8242-424242424244',
    'F24 approaching deadline test',
    'f24-requester@howard.edu',
    'Computer Science',
    'department',
    600,
    '2027-01-15',
    'medium',
    'Temporary F24 reminder test request',
    'submitted',
    'Department Budget',
    '{"routing":{"primaryQueue":"department_budget","primaryLabel":"Department Budget","approvalChain":[{"step":1,"queue":"department_budget","label":"Department Budget"}]}}'::jsonb
  ),
  (
    'a2424242-4242-4242-8242-424242424243',
    'FR-F24-ESCALATION-TEST',
    'f2424242-4242-4242-8242-424242424244',
    'F24 overdue deadline test',
    'f24-requester@howard.edu',
    'Computer Science',
    'department',
    700,
    '2027-01-15',
    'medium',
    'Temporary F24 escalation test request',
    'submitted',
    'Department Budget',
    '{"routing":{"primaryQueue":"department_budget","primaryLabel":"Department Budget","approvalChain":[{"step":1,"queue":"department_budget","label":"Department Budget"}]}}'::jsonb
  );

CREATE TEMP TABLE f24_test_stages (
  test_case TEXT PRIMARY KEY,
  request_id UUID NOT NULL,
  stage_id UUID NOT NULL
);

INSERT INTO f24_test_stages (test_case, request_id, stage_id)
VALUES
  (
    'approval',
    'a2424242-4242-4242-8242-424242424241',
    public.f16_start_initial_approval_stage(
      'a2424242-4242-4242-8242-424242424241'
    )
  );

-- Create reminder and escalation stages with their deadlines already set.
WITH stage_inputs (test_case, request_id, started_at, duration_hours, deadline_at) AS (
  VALUES
    (
      'reminder',
      'a2424242-4242-4242-8242-424242424242'::uuid,
      pg_catalog.now(),
      12,
      pg_catalog.now() + INTERVAL '12 hours'
    ),
    (
      'escalation',
      'a2424242-4242-4242-8242-424242424243'::uuid,
      pg_catalog.now() - INTERVAL '2 hours',
      1,
      pg_catalog.now() - INTERVAL '1 hour'
    )
),
inserted_stages AS (
  INSERT INTO public.approval_stage_tracking (
    request_id,
    workflow_revision,
    stage_order,
    queue_id,
    stage_name,
    started_at,
    duration_hours,
    deadline_at,
    status
  )
  SELECT
    request_id,
    1,
    1,
    'department_budget',
    'Department Budget',
    started_at,
    duration_hours,
    deadline_at,
    'active'
  FROM stage_inputs
  RETURNING id, request_id
)
INSERT INTO f24_test_stages (test_case, request_id, stage_id)
SELECT
  stage_inputs.test_case,
  inserted_stages.request_id,
  inserted_stages.id
FROM inserted_stages
JOIN stage_inputs USING (request_id);

SELECT set_config(
  'f24.test.approval_stage_id',
  (SELECT stage_id::text FROM f24_test_stages WHERE test_case = 'approval'),
  true
);


-- ------------------------------------------------------------
-- 5. Stage assignment is enforced during approval
-- ------------------------------------------------------------

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.approval_stage_reviewer_assignments
    WHERE approval_stage_id IN (SELECT stage_id FROM f24_test_stages)
      AND reviewer_user_id = 'f2424242-4242-4242-8242-424242424242'
      AND revoked_at IS NULL
  ),
  3,
  'Active queue assignment is snapshotted onto each new active stage'
);

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424243',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424243","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT throws_ok(
  format(
    'SELECT public.f16_record_approval_decision(%L::uuid, %L::uuid, %L, NULL)',
    'a2424242-4242-4242-8242-424242424241',
    current_setting('f24.test.approval_stage_id'),
    'approve'
  ),
  'P0001',
  'You are not assigned to this approval stage.',
  'A reviewer without a stage assignment cannot approve the request'
);

RESET ROLE;

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424242',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424242","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT lives_ok(
  format(
    'SELECT public.f16_record_approval_decision(%L::uuid, %L::uuid, %L, NULL)',
    'a2424242-4242-4242-8242-424242424241',
    current_setting('f24.test.approval_stage_id'),
    'approve'
  ),
  'A reviewer with an active stage assignment can approve the request'
);

RESET ROLE;

SELECT is(
  (
    SELECT status::text
    FROM public.financial_requests
    WHERE id = 'a2424242-4242-4242-8242-424242424241'
  ),
  'approved',
  'The assigned reviewer''s approval completes the one-stage workflow'
);


-- ------------------------------------------------------------
-- 6. Reminder and escalation deadlines were set during stage insertion.
-- F19 makes stage-history fields immutable after insertion.


-- 7. Verify reminder and escalation creation and deduplication
-- ------------------------------------------------------------

SELECT lives_ok(
  $$SELECT public.f24_process_deadline_notifications()$$,
  'The F24 processor runs successfully'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notification_events
    WHERE notification_type = 'reminder'
      AND request_id = 'a2424242-4242-4242-8242-424242424242'
  ),
  1,
  'An approaching active stage creates one reminder event'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notification_events
    WHERE notification_type = 'escalation'
      AND request_id = 'a2424242-4242-4242-8242-424242424243'
  ),
  1,
  'An overdue active stage creates one escalation event'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notifications
    WHERE notification_type = 'reminder'
      AND recipient_user_id = 'f2424242-4242-4242-8242-424242424242'
      AND request_id = 'a2424242-4242-4242-8242-424242424242'
  ),
  1,
  'Reminder is delivered to the assigned reviewer'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notifications
    WHERE notification_type = 'escalation'
      AND recipient_user_id = 'f2424242-4242-4242-8242-424242424241'
      AND request_id = 'a2424242-4242-4242-8242-424242424243'
  ),
  1,
  'Escalation is delivered to the administrator'
);

SELECT lives_ok(
  $$SELECT public.f24_process_deadline_notifications()$$,
  'A repeated F24 processing run completes successfully'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notification_events
    WHERE notification_type = 'reminder'
  ),
  1,
  'Repeated processing does not duplicate reminder events'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notification_events
    WHERE notification_type = 'escalation'
  ),
  1,
  'Repeated processing does not duplicate escalation events'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notifications
    WHERE notification_type = 'reminder'
  ),
  1,
  'Repeated processing does not duplicate reviewer notifications'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notifications
    WHERE notification_type = 'escalation'
      AND request_id = 'a2424242-4242-4242-8242-424242424243'
  ),
  2,
  'Repeated processing does not duplicate administrator notifications'
);


-- ------------------------------------------------------------
-- 8. Verify recipient-specific RLS and read-state updates
-- ------------------------------------------------------------

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424242',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424242","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT is(
  (SELECT count(*)::integer FROM public.f24_notifications),
  1,
  'The assigned reviewer can see their reminder notification'
);

SELECT is(
  (SELECT count(*)::integer FROM public.f24_notification_events),
  0,
  'A reviewer cannot read the administrator notification audit'
);

SELECT lives_ok(
  $$UPDATE public.f24_notifications
    SET read_at = now()
    WHERE notification_type = 'reminder'
      AND recipient_user_id = auth.uid()$$,
  'A reviewer can mark their own reminder as read'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.f24_notifications
    WHERE notification_type = 'reminder'
      AND read_at IS NOT NULL
  ),
  1,
  'The reviewer''s read state is recorded'
);

RESET ROLE;

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424241',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424241","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT is(
  (SELECT count(*)::integer FROM public.f24_notifications),
  1,
  'The administrator can see their escalation notification'
);

SELECT is(
  (SELECT count(*)::integer FROM public.f24_notification_events),
  2,
  'The administrator can inspect the reminder and escalation audit'
);

RESET ROLE;

SELECT set_config(
  'request.jwt.claim.sub',
  'f2424242-4242-4242-8242-424242424243',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"f2424242-4242-4242-8242-424242424243","role":"authenticated"}',
  true
);

SET LOCAL ROLE authenticated;

SELECT is(
  (SELECT count(*)::integer FROM public.f24_notifications),
  0,
  'An unassigned reviewer cannot see another reviewer''s notifications'
);

RESET ROLE;

SELECT * FROM finish();

ROLLBACK;
