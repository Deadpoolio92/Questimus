## API Security

Beyond the decision-tree in `references/patterns/security-testing.md` and auth-method selection in `references/patterns/auth.md`, here is implementation-level defense guidance — authentication, input validation, and data protection to apply when building the API (rate limiting itself is covered in `references/rate-limiting-implementation.md`).

### Authentication & authorization
- Choose a token strategy (JWT, OAuth 2.0, API keys) per `references/patterns/auth.md`; add role-based access control (RBAC) and, for sensitive operations, MFA.
- Short-lived access tokens (about 1 hour) plus a revocable refresh token stored server-side — don't rely on JWT expiry alone for revocation.
- Verify authorization per-request, not just authentication — check the resource belongs to the requester, not only that they're logged in (the OWASP #1: Broken Object Level Authorization).

### Input validation & injection prevention
- Validate every input against a schema (e.g., Zod) before touching business logic; prefer allowlists over blocklists.
- Always use parameterized queries or an ORM — never string-concatenate user input into a query.
- Sanitize any HTML/rich-text input before storage or render (e.g., DOMPurify with an explicit allowed-tags list) to prevent stored XSS.

### Data protection
- HTTPS/TLS everywhere; encrypt sensitive fields at rest.
- Never put sensitive data in a JWT payload — it's signed, not encrypted.
- Sanitize error responses in production: log full errors server-side, return generic messages to the client (stack traces and ORM constraint errors leak schema details).
- Apply security headers (CSP, HSTS, frame-deny, no-sniff — e.g., via Helmet.js) and lock CORS down to trusted origins.

### Common pitfalls
- **Hardcoded/weak JWT secrets** — load from environment, require a strong (256-bit+) random secret, fail startup if absent.
- **Weak password policy** — prefer NIST SP 800-63B length + breach-checking over composition rules (below).
- **Authentication without authorization** — a route that checks `authenticateToken` but never verifies the resource owner or role is still exploitable.

### Auth Hardening (Password Policy, Secret Redaction & Fail-Closed Errors)

1. **Single-sourced NIST `13..72` password bounds (no composition rules):** Define `AUTH_MIN_PASSWORD_LENGTH = 13` and `AUTH_MAX_PASSWORD_LENGTH = 72` (conservative bcrypt/scrypt byte ceiling) in one shared module consumed by auth config, invite-accept flows, and UI `maxLength` attributes. Avoid arbitrary symbol/uppercase composition rules (which drive predictable patterns).
2. **Fail-closed HIBP breach check:** Query `https://api.pwnedpasswords.com/range/${sha1Prefix5}` with `Add-Padding: true` and a strict timeout (e.g., `AbortSignal.timeout(5000)`), matching the remaining hash suffix locally (k-anonymity). **Fail closed** on network timeout or non-2xx status — block account/password creation rather than silently skipping the breach check.
3. **Auth instance secret redaction & narrow facade:** Frameworks like `better-auth` attach `options` (containing secrets) and `$context` directly on the instance as enumerable properties:
   - Mark `options` and `$context` `enumerable: false` via `Object.defineProperty` (blocks `console.log`/`util.inspect` and `{ ...instance }` spread, which ignore `toJSON`).
   - Also define a non-enumerable `toJSON` returning `{ ...instance, options: "[REDACTED]" }` as defense-in-depth for `JSON.stringify`.
   - Expose only a narrow `getAuth(): { handler, api }` facade to application callers (keep raw instance access test-only), disable verbose auth framework error logging on unauthenticated endpoints (`logger: { disabled: true }`, `onAPIError: { throw: true }`), and mark server-owned fields like `role` with `input: false`.
4. **Fail-closed `getAuthErrorStatus()` mapping:** Extract numeric `statusCode`/`status` (`100..599`) and normalized uppercase status-name strings symmetrically; if an error looks like an `APIError`, has an object `body`, or is an `Error` instance with a missing or unrecognized status, **fail closed to `500`** so raw backend failures are routed to server error boundaries rather than leaked to client forms.

### OWASP API Security Top 10 (reference checklist)
Broken Object Level Authorization · Broken Authentication · Broken Object Property Level Authorization · Unrestricted Resource Consumption · Broken Function Level Authorization · Unrestricted Access to Sensitive Business Flows · SSRF · Security Misconfiguration · Improper Inventory Management · Unsafe Consumption of APIs.
