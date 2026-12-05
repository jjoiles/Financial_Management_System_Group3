import { describe, expect, it } from "vitest";
import { canEnterAuthenticatedApp, getMfaPresentation } from "@/lib/mfa-access";

describe("authenticator access state", () => {
  it("allows an authenticated AAL2 session to enter", () => {
    expect(canEnterAuthenticatedApp(true, true)).toBe(true);
  });

  it("requires a new account without an authenticator to complete setup", () => {
    expect(canEnterAuthenticatedApp(true, false)).toBe(false);
    expect(getMfaPresentation(false, false).label).toBe("Set up 2FA");
  });

  it("requires an enrolled but unverified session to verify", () => {
    expect(canEnterAuthenticatedApp(true, false)).toBe(false);
    expect(getMfaPresentation(false, true).label).toBe("2FA verification required");
  });

  it("never labels an AAL1 session as verified", () => {
    expect(getMfaPresentation(false, true).verified).toBe(false);
    expect(getMfaPresentation(false, false).detail).toBe("authenticator verification required");
  });

  it("keeps signed-out users outside the application", () => {
    expect(canEnterAuthenticatedApp(false, true)).toBe(false);
  });
});
