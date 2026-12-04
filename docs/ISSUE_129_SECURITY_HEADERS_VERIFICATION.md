# Issue #129 — Security Headers Verification

**Issue:** [#129 — Security headers in wrangler.jsonc](https://github.com/jjoiles/Financial_Management_System_Group3/issues/129)  
**Branch:** `lab5/issue-129-security-headers`  
**Verification scope:** Local Cloudflare Worker build and response headers

## 1. Implementation

Security headers are applied through global TanStack Start server middleware in `src/start.ts`.

The middleware configures:

| Header | Configured value |
|---|---|
| `X-Content-Type-Options` | `nosniff` |
| `X-Frame-Options` | `DENY` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=()` |
| `Strict-Transport-Security` | `max-age=31536000` on HTTPS requests only |

The CSRF middleware is also explicitly included in the request middleware configuration.

**Wrangler configuration note:** The Wrangler schema does not provide a generic response-header setting for this Worker-based SSR application. Therefore, response headers are applied through TanStack Start middleware rather than a generic `headers` property in `wrangler.jsonc`.

## 2. Automated verification

The following checks completed successfully:

- `npx tsc --noEmit` — passed.
- `npm test` — 49 test files passed; 1,542 tests passed and 12 were skipped.
- `npm run build` — passed, including the Cloudflare/Nitro build.

The build emitted existing deprecation and bundling warnings, but completed successfully.

## 3. Local Worker response verification

The application was started using the generated Cloudflare Worker preview:

```bash
npx wrangler --cwd .output dev
```

The local Worker returned HTTP 200. Response headers were checked using:

```bash
curl -sS -D - -o /dev/null http://localhost:8787/
```

Observed response headers:

```text
HTTP/1.1 200 OK
permissions-policy: camera=(), microphone=(), geolocation=()
referrer-policy: strict-origin-when-cross-origin
x-content-type-options: nosniff
x-frame-options: DENY
```

All four non-HSTS headers were present in the local HTTP response.

HSTS was correctly absent because the middleware only sets `Strict-Transport-Security` for HTTPS requests. HTTPS behavior still requires verification.

## 4. Deployment verification status

**Pending — not verified on a deployed environment.**

The repository's release-candidate submission documents a NO-GO decision for production deployment and requires project-owner approval before deployment.

No production deployment was performed for this issue. A deployed URL and authorized non-production environment were not available during this verification.

## 5. Acceptance criteria

- [x] Security headers implemented through global server middleware.
- [x] Local Cloudflare Worker response verified for four non-HSTS headers.
- [ ] Security headers verified on an authorized deployed HTTPS application.
- [ ] HSTS verified on the deployed HTTPS response.

**Conclusion:** The implementation, automated checks, build, and local Worker HTTP verification passed. The deployed-environment acceptance criterion remains pending authorized deployment and HTTPS verification. This note does not claim production approval or full deployment verification. Don't commit or push it yet
