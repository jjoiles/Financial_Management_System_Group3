import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const sql = readFileSync(
  new URL("../../../drizzle/migrations/0011_admin_self_review_start_review.sql", import.meta.url),
  "utf8",
);

describe("administrator self-review database authorization", () => {
  it("requires exact administrator permission bound to the authenticated identity for self-review", () => {
    expect(sql).toContain(
      "is_admin := public.has_role(auth.uid(), 'admin'::public.app_role) IS TRUE",
    );
    expect(sql).toContain("OLD.user_id = auth.uid() AND NOT is_admin");
    expect(sql).toContain("Only administrators can review their own request.");
  });
  it("waives AAL2 only for administrator Submitted to Under Review transitions", () => {
    expect(sql).toContain(
      "IF NOT (is_admin AND OLD.status = 'submitted'::public.request_status AND NEW.status = 'under_review'::public.request_status)",
    );
    expect(sql).toContain("AND COALESCE(auth.jwt() ->> 'aal', '') <> 'aal2' THEN");
  });
  it("keeps authorization, valid transitions and non-public execution", () => {
    expect(sql).toContain("public.is_admin_or_reviewer(auth.uid()) IS NOT TRUE");
    expect(sql).toContain("SECURITY INVOKER");
    expect(sql).toContain(
      "REVOKE ALL ON FUNCTION public.guard_financial_request_status() FROM PUBLIC, anon, authenticated, service_role",
    );
    expect(sql).toContain("Status change is not allowed by the approval workflow.");
  });
  it("records actor identity and explicit administrator self-actions in automatic audit evidence", () => {
    expect(sql).toContain("actor UUID:=auth.uid()");
    expect(sql).toContain("self_action := actor IS NOT NULL AND actor=OLD.user_id");
    expect(sql).toContain("'actorUserId',actor,'selfAction',self_action");
    expect(sql).toContain("Administrator self-action.");
    expect(sql).toContain("public.f5_record_audit(NEW.id,actor,'status_changed'");
  });
  it("preserves existing notification functions and records", () => {
    expect(sql).not.toMatch(/DROP|DELETE FROM|TRUNCATE|CREATE POLICY|ALTER POLICY/i);
    expect(sql).not.toContain("CREATE OR REPLACE FUNCTION public.f10_");
    expect(sql).not.toContain("CREATE OR REPLACE FUNCTION public.f11_");
  });
});
