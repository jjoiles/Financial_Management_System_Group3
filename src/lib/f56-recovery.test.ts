import { describe, expect, it } from "vitest";
import { verifyRecoveryCaller } from "./f56-recovery";

describe("F5/F6 protected background recovery", () => {
  const credential = "isolated-test-credential-not-for-deployment-2026";
  it("requires the separately configured credential", async () => {
    expect(await verifyRecoveryCaller(undefined, `Bearer ${credential}`)).toBe(false);
    expect(await verifyRecoveryCaller("short", "Bearer short")).toBe(false);
  });
  it("rejects missing, oversized and incorrect credentials", async () => {
    expect(await verifyRecoveryCaller(credential, null)).toBe(false);
    expect(await verifyRecoveryCaller(credential, credential)).toBe(false);
    expect(await verifyRecoveryCaller(credential, `Bearer ${"a".repeat(513)}`)).toBe(false);
    expect(await verifyRecoveryCaller(credential, `Bearer ${credential}x`)).toBe(false);
  });
  it("accepts only the exact configured credential", async () => {
    expect(await verifyRecoveryCaller(credential, `Bearer ${credential}`)).toBe(true);
  });
});