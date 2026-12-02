import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

/**
 * Static checks for the F20 attachment authorization migration (Approach A).
 * Database behaviour is verified in a disposable database by
 * verification/f20_attachment_authorization_disposable_db.sh, which runs
 * verification/f20_attachment_authorization.sql.
 *
 * Requirements: docs/F20_Attachment_Authorization_Decision_Record.md (AA-1 to
 * AA-8) and docs/F20_Attachment_Authorization_Implementation_Plan.md (G1 to
 * G4, G7, G8-c).
 */

const MIGRATIONS_URL = new URL("../../../supabase/migrations/", import.meta.url);
const F20_FILE = "20261202120000_f20_attachment_authorization.sql";
const LATEST_F19_FILE = "20261119130000_f19_5_4_2_event_provenance.sql";

const migrationFiles = readdirSync(MIGRATIONS_URL)
  .filter((name) => name.endsWith(".sql"))
  .sort();
const readMigration = (name: string) =>
  readFileSync(new URL(name, MIGRATIONS_URL), "utf8").replace(/\r\n/g, "\n");

/** SQL with `--` comments removed, so comments cannot satisfy or break a check. */
const stripComments = (sql: string) =>
  sql
    .split("\n")
    .map((line) => line.replace(/--.*$/, ""))
    .join("\n");

const code = stripComments(readMigration(F20_FILE));

type Policy = { name: string; table: string; command: string; role: string; body: string };

/** Every CREATE POLICY statement in the migration. */
const policies: Policy[] = [
  ...code.matchAll(
    /CREATE POLICY "([^"]+)"\s+ON\s+([\w.]+)\s+FOR\s+(\w+)\s+TO\s+(\w+)\s+(?:USING|WITH CHECK)\s*\(([\s\S]*?)\n\);/g,
  ),
].map((match) => ({
  name: match[1],
  table: match[2],
  command: match[3].toUpperCase(),
  role: match[4],
  body: match[5].replace(/\s+/g, " "),
}));

const policyFor = (table: string, command: string) => {
  const found = policies.filter((policy) => policy.table === table && policy.command === command);
  expect(found, `${command} policy on ${table}`).toHaveLength(1);
  return found[0];
};

describe("F20 attachment authorization migration", () => {
  it("sorts after every F13 and F19 migration", () => {
    const index = migrationFiles.indexOf(F20_FILE);
    expect(index).toBeGreaterThan(-1);
    expect(index).toBeGreaterThan(migrationFiles.indexOf(LATEST_F19_FILE));
    for (const name of migrationFiles.filter((file) => /_f1[39]_/.test(file))) {
      expect(name < F20_FILE, `${name} sorts before ${F20_FILE}`).toBe(true);
    }
  });

  it("replaces every previous request_attachments and Storage policy", () => {
    for (const [name, table] of [
      ["Users can add attachments to own requests", "public.request_attachments"],
      ["Users can view permitted attachments", "public.request_attachments"],
      ["Users can remove own attachments", "public.request_attachments"],
      ["Users can view permitted request files", "storage.objects"],
      ["Users can upload own request files", "storage.objects"],
      ["Users can update own request files", "storage.objects"],
      ["Users can delete own request files", "storage.objects"],
    ]) {
      expect(code).toMatch(
        new RegExp(`DROP POLICY IF EXISTS "${name}"\\s+ON ${table.replace(".", "\\.")};`),
      );
    }
    expect(policies.every((policy) => policy.role === "authenticated")).toBe(true);
  });

  it("drops every policy it creates first, so it can be reapplied", () => {
    expect(policies).toHaveLength(6);
    for (const policy of policies) {
      const drop = code.indexOf(`DROP POLICY IF EXISTS "${policy.name}"\nON ${policy.table};`);
      const create = code.indexOf(`CREATE POLICY "${policy.name}"\nON ${policy.table}\n`);
      expect(drop, policy.name).toBeGreaterThan(-1);
      expect(drop, policy.name).toBeLessThan(create);
    }
  });

  it("binds metadata inserts to the caller, the caller's own request and the request namespace (AA-1, G2)", () => {
    const insert = policyFor("public.request_attachments", "INSERT");
    expect(insert.body).toContain("user_id = auth.uid()");
    expect(insert.body).toMatch(
      /fr\.id = request_attachments\.request_id AND fr\.user_id = auth\.uid\(\)/,
    );
    expect(insert.body).toContain("array_length(string_to_array(file_path, '/'), 1) = 3");
    expect(insert.body).toContain("split_part(file_path, '/', 1) = auth.uid()::TEXT");
    expect(insert.body).toContain("split_part(file_path, '/', 2) = request_id::TEXT");
    expect(insert.body).toContain("split_part(file_path, '/', 3) <> ''");
    // G8-c: no Storage-object existence check in this remediation.
    expect(insert.body).not.toMatch(/storage\./i);
  });

  it("makes visibility follow the parent request and limits deletion to the uploader (AA-2, AA-3, G1)", () => {
    const select = policyFor("public.request_attachments", "SELECT");
    expect(select.body).toMatch(
      /EXISTS \( SELECT 1 FROM public\.financial_requests fr WHERE fr\.id = request_attachments\.request_id \)/,
    );
    expect(select.body).not.toMatch(/user_id = auth\.uid\(\)/);

    const remove = policyFor("public.request_attachments", "DELETE");
    expect(remove.body).toContain("user_id = auth.uid()");
    expect(remove.body).toMatch(
      /financial_requests fr WHERE fr\.id = request_attachments\.request_id/,
    );

    for (const policy of policies.filter((p) => p.command === "DELETE")) {
      expect(policy.body, policy.name).not.toMatch(/admin|has_role|f16_is_admin/i);
    }
  });

  it("applies the same ownership and namespace rules to Storage and disables overwrite (G2, G3)", () => {
    const upload = policyFor("storage.objects", "INSERT");
    expect(upload.body).toContain("bucket_id = 'request-attachments'");
    expect(upload.body).toContain("array_length(string_to_array(name, '/'), 1) = 3");
    expect(upload.body).toContain("split_part(name, '/', 1) = auth.uid()::TEXT");
    expect(upload.body).toMatch(
      /fr\.id::TEXT = split_part\(name, '\/', 2\) AND fr\.user_id = auth\.uid\(\)/,
    );

    const read = policyFor("storage.objects", "SELECT");
    expect(read.body).toMatch(/fr\.id::TEXT = split_part\(name, '\/', 2\)/);

    const remove = policyFor("storage.objects", "DELETE");
    expect(remove.body).toContain("split_part(name, '/', 1) = auth.uid()::TEXT");

    expect(policies.some((policy) => policy.command === "UPDATE")).toBe(false);
  });

  it("narrows table privileges without granting anything or touching service_role (G4, G7)", () => {
    expect(code).toMatch(
      /REVOKE UPDATE, TRUNCATE, TRIGGER, REFERENCES\s+ON TABLE public\.request_attachments\s+FROM authenticated;/,
    );
    expect(code).toMatch(
      /REVOKE SELECT, INSERT, UPDATE, DELETE, TRUNCATE, TRIGGER, REFERENCES\s+ON TABLE public\.request_attachments\s+FROM anon;/,
    );
    expect(code).toContain(
      "REVOKE MAINTAIN ON TABLE public.request_attachments FROM anon, authenticated",
    );
    expect(code).not.toMatch(/\bGRANT\b/);
    expect(code).not.toMatch(/service_role/);
  });

  it("does not change triggers, functions, session-setting trust or the audit tables", () => {
    expect(code).not.toMatch(/CREATE (OR REPLACE )?(FUNCTION|TRIGGER)/i);
    expect(code).not.toMatch(/DROP (FUNCTION|TRIGGER)/i);
    expect(code).not.toMatch(/current_setting\(\s*'app\.|set_config/i);
    expect(code).not.toMatch(/ON (TABLE )?public\.(workflow_events|financial_requests)\b(?! fr)/);
  });

  it("is the last migration to define request_attachments policies", () => {
    const later = migrationFiles.filter((name) => name > F20_FILE);
    for (const name of later) {
      expect(stripComments(readMigration(name)), name).not.toMatch(
        /POLICY[\s\S]*?ON public\.request_attachments/,
      );
    }
  });
});
