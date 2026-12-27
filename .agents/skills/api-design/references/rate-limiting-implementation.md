## Rate Limiting Patterns

Beyond the strategy-selection quick-reference in `references/patterns/rate-limiting.md`, here is implementation-level guidance for building production rate limiting into an API.

### Algorithms

| Algorithm | Behavior | Best for |
|-----------|----------|----------|
| **Token bucket** | Bucket refills at a fixed rate; each request consumes a token; allows short bursts up to bucket capacity | Most general-purpose APIs — smooths traffic while allowing legitimate bursts |
| **Sliding window** | Counts requests in a rolling time window (not fixed buckets) | Strict, precise limits where fixed-window edge bursts are unacceptable |
| **Fixed window** | Simple counter reset every N seconds | Low-stakes, easy-to-reason-about limits; accepts edge-of-window burst doubling |
| **Leaky bucket** | Requests queue and drain at a constant rate | Smoothing bursty traffic into steady downstream load |

### Scope and policy

- **Per-IP** — baseline abuse protection for anonymous traffic.
- **Per-API-key / per-user** — tiered quotas (free/pro/enterprise), independent of IP.
- **Per-endpoint** — expensive endpoints (search, export, AI calls) get tighter limits than cheap reads.
- **Global** — protect shared downstream resources (a rate-limited third-party API you call) regardless of caller.

### Distributed rate limiting

Single-instance in-memory counters don't work once an API runs on multiple nodes — a client can get N requests per node instead of N total. Use a shared store:

- **Redis** — atomic `INCR` + `EXPIRE` for fixed/sliding window counters, or a Lua script for atomic token-bucket check-and-decrement (avoids race conditions between the read and the write). This is the standard approach for distributed APIs.
- **Sliding window log in Redis** — sorted set keyed per client, score = request timestamp; trim entries outside the window on each check (`ZREMRANGEBYSCORE`), then `ZCARD` to count.
- **Sticky sessions** (not recommended) — route a client to the same node so local counters work; brittle, breaks under node failure/scaling.

### Response contract

Always tell the caller where they stand — don't just fail silently:

```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 42
X-RateLimit-Reset: 1730000000
Retry-After: 30          # on 429 responses
```

Return `429 Too Many Requests` (not `403`) when the limit is exceeded, with a body explaining the limit and reset time.

### Bypass and operational concerns

- Whitelist internal/health-check traffic and trusted service-to-service calls explicitly — don't let internal monitoring trip the same limits as public clients.
- Provide an emergency override path (config flag, not code deploy) for incident response when limits are misconfigured too tight.
- Monitor limit-hit rates as a signal: sustained hits from one client → likely abuse; hits across many clients right after a limit change → likely misconfiguration.

---

## Dual-Bucket Auth Rate Limiting (IP + Account Email)

Auth endpoints (`/sign-in`, `/sign-up`, `/change-password`, `/request-password-reset`, OTP flows) need stricter, harder-to-bypass limiting than general API traffic. Port these five invariants (adapted from production `rate-limit.ts` + `rate-limiter-flexible`):

1. **`normalizePath` before rule lookup:** Strip query/hash (`[?#]`), ensure a leading slash, convert `\` → `/`, collapse `\/+` → `/`, strip the auth base prefix (`/api/auth`), and trim trailing slashes (preserving `/`) *before* matching route rules (`SIGN_IN_UP`, `PASSWORD_RESET`, `DEFAULT`). Without pre-normalization, `/api/auth//sign-in/email/` or `\sign-in` downgrades to the permissive default bucket and fragments counters.
2. **Bounded streaming body inspection (`MAX_EMAIL_BODY_SIZE` = 64 KB + timeout):** To extract an email key from `POST` bodies without OOM/CPU DoS via padded bodies, reject `Content-Length` headers that are non-numeric or `> 64 * 1024`, then stream `request.clone().body.getReader()` under an `AbortController` timeout (e.g., 5 s), aborting immediately if `receivedBytes > 64 * 1024`. On `payload_too_large`, consume 1 IP-bucket point if client IP is resolved (do **not** consume the shared fallback bucket when IP is unknown, preventing unauthenticated shared DoS).
3. **Explicit `trustedProxies` CIDR hop walking:** Only read `X-Forwarded-For` when an explicit `trustedProxies` IP/CIDR allowlist is non-empty, walking hops right-to-left with an audited matcher (e.g., `@better-auth/core/utils/ip` `getIPFromHeader`). **Never** blindly trust a single-value `X-Forwarded-For` when `trustedProxies` is empty, and **never** fall back to `"127.0.0.1"` in dev/test (which collapses distinct accounts into one bucket and masks spoofing).
4. **Dual-bucket ordering + shared fallback:** Build `keysToConsume` as `[ip:<ip>|<path>, email:<email>|<path>]` (falling back to `shared|<path>` *only* when neither resolves). IP checks stop single-source sprays across accounts; email checks stop distributed credential stuffing across rotating IPs.
5. **Pre-check + `reward` quota-refund on partial rejection:** Before consuming any point, inspect `limiter.get(key)` for all keys in `keysToConsume` — if any key already has `remainingPoints <= 0`, reject immediately so an already-locked account does not burn a caller's IP quota under concurrent bursts. During sequential `consume(key, 1)`, if a later bucket rejects, call `limiter.reward(consumedKey, 1)` on every key already consumed in that call so an attacker on a blocked/parallel IP cannot exhaust an innocent victim's email bucket.
