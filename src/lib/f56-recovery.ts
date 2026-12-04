/** Shared credential verifier; bounded input and constant-time digest comparison. */
export async function verifyRecoveryCaller(expected: string | undefined, authorization: string | null) {
  if (!expected || expected.length < 32 || !authorization?.startsWith("Bearer ")) return false;
  const received = authorization.slice(7);
  if (received.length < 32 || received.length > 512) return false;
  const encoder = new TextEncoder();
  const [left, right] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
    crypto.subtle.digest("SHA-256", encoder.encode(received)),
  ]);
  const a = new Uint8Array(left);
  const b = new Uint8Array(right);
  let difference = 0;
  for (let index = 0; index < a.length; index += 1) difference |= (a[index] ?? 0) ^ (b[index] ?? 0);
  return difference === 0;
}