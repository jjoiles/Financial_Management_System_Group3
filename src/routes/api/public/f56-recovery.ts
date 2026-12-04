import { createFileRoute } from "@tanstack/react-router";
import { verifyRecoveryCaller } from "@/lib/f56-recovery";
import { authenticateCronRequest } from "@/integrations/supabase/cron-auth";

export const Route = createFileRoute("/api/public/f56-recovery")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const expected = process.env["F56_RECOVERY_SHARED_SECRET"];
        const headers = { "Cache-Control": "no-store" };
        // Disabled until separately approved service configuration is installed.
        if (!expected || expected.length < 32) return Response.json({ error: "Recovery service is not configured." }, { status: 503, headers });
        // Accept the F5/F6 shared secret or the platform-managed schedule credential.
        const sharedOk = await verifyRecoveryCaller(expected, request.headers.get("Authorization"));
        const cronOk = !sharedOk && process.env["LOVABLE_CRON_SECRET"] ? (await authenticateCronRequest(request)) === null : false;
        if (!sharedOk && !cronOk) {
          return Response.json({ error: "Unauthorized." }, { status: 401, headers });
        }
        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
        // Separate transactions: linking first creates durable audit records;
        // Activity replay then sees committed link/audit work.
        const links = await supabaseAdmin.rpc("f6_retry_link_jobs", { _limit: 25 });
        const audit = await supabaseAdmin.rpc("f5_retry_audit_records", { _limit: 50 });
        if (links.error || audit.error) {
          return Response.json({ error: "Recovery could not complete. Pending work was retained." }, { status: 503, headers });
        }
        const [pendingLinks, pendingAudit] = await Promise.all([
          supabaseAdmin.from("f6_link_jobs").select("request_id", { count: "exact", head: true }).is("completed_at", null),
          supabaseAdmin.from("f5_audit_records").select("id", { count: "exact", head: true }).is("delivered_at", null),
        ]);
        if (pendingLinks.error || pendingAudit.error) return Response.json({ error: "Recovery backlog could not be checked." }, { status: 503, headers });
        return Response.json({ links: links.data, audit: audit.data, pendingLinks: pendingLinks.count ?? 0, pendingAudit: pendingAudit.count ?? 0 }, { headers });
      },
    },
  },
});