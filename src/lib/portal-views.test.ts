import { describe, expect, it } from "vitest";
import { getAvailablePortalViews, resolvePortalView } from "./portal-views";
import type { UserRole } from "./mock-data";

describe("administrator/requester presentation views", () => {
  it("allows admin-only accounts to switch to requester", () => {
    expect(getAvailablePortalViews(["admin"])).toEqual(["admin", "requester"]);
    expect(resolvePortalView(["admin"], "requester")).toBe("requester");
  });
  it("preserves administrator roles while switching back and forth", () => {
    const roles: UserRole[] = ["admin"];
    expect(resolvePortalView(roles, "requester")).toBe("requester");
    expect(resolvePortalView(roles, "admin")).toBe("admin");
    expect(roles).toEqual(["admin"]);
  });
  it("does not offer admin or leadership to requester-only accounts", () => {
    expect(getAvailablePortalViews(["requester"])).toEqual(["requester"]);
    expect(resolvePortalView(["requester"], "admin")).toBe("requester");
    expect(resolvePortalView(["requester"], "leadership")).toBe("requester");
  });
  it("drops an administrator selection when that role is revoked", () => {
    expect(resolvePortalView(["requester"], "admin")).toBe("requester");
  });
  it("keeps assigned default views and avoids duplicate requester choices", () => {
    expect(resolvePortalView(["admin"], null)).toBe("admin");
    expect(getAvailablePortalViews(["requester", "admin"])).toEqual(["requester", "admin"]);
    expect(getAvailablePortalViews(["leadership"])).toEqual(["leadership"]);
  });
});