# FastMCP 3.0 Auth Patterns (Python)

Implementation-level depth for the Python `fastmcp` framework, layered on top of the protocol-level guidance in `references/mcp/auth.md`. Use this when you've already decided (per `references/mcp/auth.md`) that you need OAuth and you're building in Python with FastMCP.

## Which class to use

| Your provider | Class | Notes |
|---|---|---|
| Supports Dynamic Client Registration (Descope, WorkOS AuthKit, modern OIDC) | `RemoteAuthProvider` | Composes a `TokenVerifier` with OAuth discovery metadata. Zero client config. |
| Doesn't support DCR (GitHub, Google, Azure, AWS, Discord, most enterprise IdPs) | `OAuthProxy` | Bridges DCR-expecting MCP clients to fixed pre-registered credentials. |
| OIDC provider without DCR (Auth0, Google, Azure AD) | `OIDCProxy` (extends `OAuthProxy`) | Auto-discovers endpoints from `/.well-known/openid-configuration`. |
| You already have tokens from elsewhere (microservices, internal issuer) | `TokenVerifier` subclass (`JWTVerifier`, `IntrospectionTokenVerifier`) | Pure resource-server pattern — validates tokens, no OAuth flow. |
| You must own the entire OAuth stack | `OAuthProvider` (Full OAuth Server) | **Avoid unless required** (air-gapped/compliance). FastMCP's own docs call this "an extremely advanced pattern most users should avoid" — use Remote OAuth instead. |

## OAuthProxy — the common case for traditional providers

```python
from fastmcp import FastMCP
from fastmcp.server.auth import OAuthProxy
from fastmcp.server.auth.providers.jwt import JWTVerifier

token_verifier = JWTVerifier(
    jwks_uri="https://your-provider.com/.well-known/jwks.json",
    issuer="https://your-provider.com",
    audience="your-app-id",
)

auth = OAuthProxy(
    upstream_authorization_endpoint="https://provider.com/oauth/authorize",
    upstream_token_endpoint="https://provider.com/oauth/token",
    upstream_client_id="your-client-id",
    upstream_client_secret="your-client-secret",   # from env in production
    token_verifier=token_verifier,
    base_url="https://your-server.com",
)
mcp = FastMCP(name="My Server", auth=auth)
```

Built-in pre-configured providers exist for common services (`GitHubProvider`, `GoogleProvider`, etc.) — prefer these over hand-rolling `OAuthProxy` params when available.

**Token architecture:** OAuthProxy does not forward upstream tokens to the client (this would be token passthrough — forbidden by spec). Instead it issues its own FastMCP JWTs, encrypts and stores the real upstream token server-side, and maps FastMCP token → upstream token via JTI. This is stronger than naive proxying and worth calling out when a user is evaluating whether to hand-roll their own proxy.

**Consent screen (confused-deputy mitigation):** `require_authorization_consent=True` (default) shows a consent page before authorizing a new client — required because one upstream OAuth app is shared across multiple MCP clients through the proxy. Never disable outside local dev/testing.

## Token verification (resource-server-only pattern)

Use when your server doesn't need to run an OAuth flow at all — just validate tokens minted elsewhere:

- **JWT** (self-contained, has JWKS endpoint): `JWTVerifier(jwks_uri=..., issuer=..., audience=...)`
- **Opaque tokens** (RFC 7662 introspection — Auth0, Okta, WorkOS): `IntrospectionTokenVerifier(introspection_url=..., client_id=..., client_secret=...)`
- **Symmetric/HMAC** (internal microservices sharing a secret): `JWTVerifier(public_key=<shared-secret>, algorithm="HS256", ...)` — despite the parameter name, `public_key` accepts a symmetric secret for HMAC algorithms.
- **Dev-only static tokens**: `StaticTokenVerifier(tokens={...})` — plaintext, never production.
- **Dev-only accept-anything**: `DebugTokenVerifier()` — bypasses all checks, dev/test only.

All the example secrets/keys in FastMCP's own docs for these patterns are placeholders (`"your-client-secret"`, `os.environ[...]`) — production guidance consistently pushes secrets to env vars, matching this vault's own auth guidance.

## Production key/storage requirements

FastMCP's dev-mode defaults (auto-generated keys in OS keyring, disk storage on Mac/Windows, ephemeral memory on Linux) are **not production-safe** — Linux tokens don't even survive a restart by default. For production:

1. Provide an explicit `jwt_signing_key` from an env var (never hardcode).
2. Provide a network-accessible `client_storage` backend (Redis, DynamoDB — see storage-backends below), not local disk.
3. Wrap custom storage in `FernetEncryptionWrapper` — without it, upstream OAuth tokens are stored **in plaintext**.

## Security considerations worth carrying forward

- **Token passthrough is forbidden** (matches `references/mcp/auth.md`'s existing guidance) — FastMCP's proxy classes enforce this by design via the token-factory pattern; hand-rolled auth must replicate it.
- **CIMD (Client ID Metadata Documents)** — FastMCP's proxy classes support CIMD (verified-domain client identity via HTTPS URL as `client_id`) as an alternative to DCR, with SSRF protection on the metadata fetch and JTI-based replay prevention for `private_key_jwt` clients. Consistent with the CIMD-over-DCR preference already in `references/mcp/auth.md`.
- **Confused deputy attacks** — explicit consent screens + signed cookies remembering prior approvals are the mitigation FastMCP ships; don't disable consent outside dev.

