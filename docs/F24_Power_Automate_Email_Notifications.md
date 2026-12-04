# F24: Power Automate deadline email notifications

## What this integration does

The F24 database processor creates in-app reminder and escalation notifications. The
`f24_email_outbox` table creates one private email-delivery record for each
in-app notification. A scheduled database function sends the record to a dedicated
Power Automate HTTP-triggered flow through `pg_net`.

The email endpoint is read from Supabase Vault. It is never stored in a browser
variable or in the application database's public tables.

### Delivery states

| State | Meaning |
|---|---|
| `pending` | Waiting for the F24 Power Automate endpoint to be configured or dispatched |
| `submitted` | The asynchronous HTTP request was queued by pg_net |
| `accepted` | The HTTP trigger returned a 2xx response |
| `failed` | The HTTP request failed or returned a non-2xx response |
| `skipped` | The recipient has no email address in Supabase Auth |

`accepted` confirms that the HTTP trigger accepted the payload. It does not
prove that the downstream email connector delivered the message to the recipient's
mailbox.

The dispatcher does not automatically retry a failed or ambiguous HTTP request.
A remote flow could have accepted a message even if a response was lost; automatically
retrying could create duplicate email. The outbox records the request ID, HTTP status,
and error so an administrator can investigate before any manual retry.

## 1. Create a dedicated Power Automate flow

Do not point the F24 dispatcher at the existing F7 `request.submitted` flow.
F24 sends a different payload and has its own trigger schema.

1. In Power Automate, create an **Automated cloud flow** named `FinReq F24 Deadline Notifications`.
2. Select **When an HTTP request is received** as the trigger.
3. Set the trigger access according to your organization's policy. The generated HTTP
   trigger URL contains the endpoint authorization token; treat it as a secret.
4. Open `docs/power-automate/finreq-deadline-notification.schema.json` and paste
   its contents into the trigger's **Request Body JSON Schema** field.
5. Add a **Response** action immediately after the trigger and return HTTP status `202`.
   This acknowledges receipt quickly so the database does not wait for the email action.
6. Add **Office 365 Outlook — Send an email (V2)** after the response action:
   - **To:** `triggerBody()?['recipient']?['email']`
   - **Subject:** `triggerBody()?['title']`
   - **Body:** include `triggerBody()?['message']`, request number, stage, queue,
     deadline, and a link to `triggerBody()?['appUrl']` when it is not null.
7. Save the flow and copy its HTTP POST URL. Do not put this URL in GitHub, source
   code, `VITE_` environment variables, or the chat.

The request includes `x-finreq-idempotency-key` and `notificationId` values. Keep
those values available in the flow run history for troubleshooting.

## 2. Store the endpoint in Supabase Vault

In the Supabase project that runs the F24 migrations, open **Database → Vault** and
create this secret:

| Name | Value | Required |
|---|---|---|
| `f24_power_automate_flow_url` | The dedicated F24 HTTP-trigger URL | Yes |
| `f24_app_base_url` | The deployed FinReq application origin, for example `https://finreq.example.edu` | Optional |

Use the exact secret names shown above. Do not expose the generated URL in application
code. Vault stores the value encrypted and the database dispatcher reads it from
`vault.decrypted_secrets`.

## 3. Apply and schedule the migration

Apply:

`supabase/migrations/20261203220000_f24_email_outbox.sql`

The migration enables `pg_net`, creates the private outbox and delivery audit,
and schedules `f24_dispatch_email_notifications()` every minute. The existing
`f24_process_deadline_notifications()` continues running every five minutes and
creates the in-app notifications that the email dispatcher consumes.

If the Vault URL is not configured yet, the dispatcher leaves outbox rows in
`pending` state. After the secret is saved, the next scheduled run dispatches
them.

## 4. Verify the integration

Run these queries in Supabase Studio using the `postgres` role:

```sql
SELECT
    status,
    count(*) AS rows
FROM public.f24_email_outbox
GROUP BY status
ORDER BY status;

SELECT
    jobname,
    schedule,
    active
FROM cron.job
WHERE jobname IN (
    'f24-deadline-notifications',
    'f24-email-outbox-dispatch'
)
ORDER BY jobname;

SELECT
    notification_id,
    recipient_email,
    status,
    attempts,
    http_status,
    last_error,
    last_attempt_at,
    response_received_at
FROM public.f24_email_outbox
ORDER BY created_at DESC
LIMIT 25;
```

The outbox is intentionally not accessible to `anon`, `authenticated`, or
`service_role` through the client API because it contains recipient email addresses
and delivery details.

## 5. Acceptance checks

- An approaching active approval stage creates one reminder event and one in-app
  notification per currently assigned reviewer.
- An overdue active approval stage creates one escalation event and one in-app
  notification per current administrator.
- Unique constraints prevent duplicate events and recipient notifications.
- The email outbox has at most one row per in-app notification.
- The dispatcher sends only to the recipient email associated with that notification.
- The dispatcher stores the HTTP request ID and response status.
- Notifications without an Auth email are marked `skipped`.
- With no Vault endpoint, email rows stay `pending` and in-app notifications
  continue to work.
- A 2xx trigger response becomes `accepted`; this is not proof of mailbox delivery.
- A failed or ambiguous request is not retried automatically, preventing an uncertain
  send from generating duplicates.

## Remaining deployment dependency

The code and migration do not create a Power Automate flow in the Microsoft tenant.
Actual email dispatch becomes active only after the dedicated HTTP-triggered flow is
saved and its URL is stored as `f24_power_automate_flow_url` in the Vault for
the same Supabase project where the migration is applied.
