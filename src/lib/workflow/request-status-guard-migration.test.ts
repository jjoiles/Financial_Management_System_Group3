import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const sql = readFileSync(
  new URL("../../../drizzle/migrations/0010_admin_request_status_management.sql", import.meta.url),
  "utf8",
);

describe("live administrator status guard migration", () => {
  it("runs with caller permissions and a restricted search path", () => {
    expect(sql).toContain("SECURITY INVOKER");
    expect(sql).not.toContain("SECURITY DEFINER");
    expect(sql).toContain("SET search_path = pg_catalog, public, pg_temp");
  });

  it("requires the signed-in caller to have AAL2 authenticator verification", () => {
    expect(sql).toContain("auth.uid() IS NULL");
    expect(sql).toContain("COALESCE(auth.jwt() ->> 'aal', '') <> 'aal2'");
  });

  it("binds authorization to the signed-in caller", () => {
    expect(sql).toContain("public.is_admin_or_reviewer(auth.uid()) IS NOT TRUE");
    expect(sql).not.toContain("is_admin_or_reviewer(OLD.user_id");
  });

  it("prevents administrators from changing their own requests' statuses", () => {
    expect(sql).toContain("IF OLD.user_id = auth.uid() THEN");
    expect(sql).toContain("Another administrator must change its status.");
  });

  it("requires Submitted to enter Under Review rather than skipping to a decision", () => {
    expect(sql).toContain(
      "OLD.status = 'submitted'::public.request_status AND NEW.status = 'under_review'::public.request_status",
    );
    expect(sql).not.toContain(
      "OLD.status = 'submitted'::public.request_status AND NEW.status = 'approved'::public.request_status",
    );
  });

  it("permits decisions only from Under Review", () => {
    expect(sql).toContain(
      "OLD.status = 'under_review'::public.request_status AND NEW.status IN ('approved'::public.request_status, 'rejected'::public.request_status)",
    );
  });

  it("permits completion only after Approved or Rejected", () => {
    expect(sql).toContain(
      "OLD.status IN ('approved'::public.request_status, 'rejected'::public.request_status) AND NEW.status = 'completed'::public.request_status",
    );
  });

  it("does not expose direct execution of the trigger function", () => {
    expect(sql).toContain(
      "REVOKE ALL ON FUNCTION public.guard_financial_request_status() FROM PUBLIC, anon, authenticated, service_role;",
    );
  });

  it("installs the guard before every persisted status update", () => {
    expect(sql).toContain("BEFORE UPDATE OF status ON public.financial_requests");
    expect(sql).toContain("FOR EACH ROW EXECUTE FUNCTION public.guard_financial_request_status();");
  });
});
