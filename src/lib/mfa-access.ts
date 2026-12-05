export function canEnterAuthenticatedApp(isAuthenticated: boolean, mfaVerified: boolean): boolean {
  return isAuthenticated && mfaVerified;
}

export function getMfaPresentation(
  mfaVerified: boolean,
  hasTotpFactor: boolean,
): { label: string; detail: string; verified: boolean } {
  if (mfaVerified) {
    return { label: "2FA verified", detail: "secure AAL2 workspace", verified: true };
  }
  return {
    label: hasTotpFactor ? "2FA verification required" : "Set up 2FA",
    detail: "authenticator verification required",
    verified: false,
  };
}
