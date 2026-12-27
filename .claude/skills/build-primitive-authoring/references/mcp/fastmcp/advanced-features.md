# FastMCP 3.0 Advanced Features (Python): Observability, Storage, Versioning

Framework-specific depth beyond the standard MCP primitives covered elsewhere in this skill.

## OpenTelemetry (built-in, zero-config)

FastMCP ships native OTEL instrumentation — spans are auto-generated for tool/resource/prompt operations with **no code changes required**. Without an SDK configured, instrumentation is a no-op (zero overhead); adding an SDK is what "turns it on."

Fastest path — auto-instrument at the process level:

```bash
pip install opentelemetry-distro opentelemetry-exporter-otlp
opentelemetry-bootstrap -a install
opentelemetry-instrument --service_name my-server --exporter_otlp_endpoint http://localhost:4317 fastmcp run server.py
```

Span names follow MCP semantic conventions: `tools/call {name}`, `resources/read {uri}`, `prompts/get {name}`. Mounted/proxied servers add a `delegate {name}` span, so trace hierarchies show delegation chains — useful for debugging which sub-server actually handled a call. FastMCP-specific attributes (`fastmcp.component.type`, `fastmcp.provider.type`, `fastmcp.delegate.original_name`) distinguish this from generic RPC tracing.

Works with any OTLP backend (Jaeger, Zipkin, Datadog, Grafana Tempo, New Relic). For local dev, `otel-desktop-viewer` or a throwaway `docker run jaegertracing/all-in-one` is lighter than standing up a full observability stack.

## Storage backends

FastMCP uses pluggable KV storage (via `py-key-value-aio`) for two things: OAuth client/token persistence and response caching. Default is in-memory everywhere — fine for dev, loses everything on restart.

| Backend | Use when |
|---|---|
| Memory (default) | Dev, single-process, don't care about restart loss |
| Disk (`DiskStore`) | Single-server production needing persistence, no multi-instance sharing |
| Redis (`RedisStore`) | Multi-server / cloud-native deployments, distributed cache or shared OAuth state |
| DynamoDB / MongoDB / others | Existing cloud infra — `py-key-value-aio` has adapters for most common stores |

**Security-critical:** OAuth token storage should always be wrapped in `FernetEncryptionWrapper` — without it, upstream OAuth tokens land in plaintext on whatever backend you chose. This applies regardless of backend (disk or Redis).

```python
from key_value.aio.stores.redis import RedisStore
from key_value.aio.wrappers.encryption import FernetEncryptionWrapper
from cryptography.fernet import Fernet

client_storage = FernetEncryptionWrapper(
    key_value=RedisStore(host="redis.example.com", port=6379),
    fernet=Fernet(os.environ["STORAGE_ENCRYPTION_KEY"]),
)
```

Same storage layer also backs `ResponseCachingMiddleware` for caching tool/resource/prompt results — swap `cache_storage=DiskStore(...)` or `RedisStore(...)` for persistence across restarts or across server instances.

## Component versioning

Lets you register multiple implementations of the same tool/resource/prompt under one identifier and serve different API surfaces from a single codebase — avoids maintaining separate v1/v2 deployments.

```python
@mcp.tool(version="1.0")
def calculate(x: int, y: int) -> int:
    return x + y

@mcp.tool(version="2.0")
def calculate(x: int, y: int, z: int = 0) -> int:
    return x + y + z
```

- Clients see the **highest** version by default; request a specific one via the FastMCP client's `version=` kwarg, or via `_meta.fastmcp.version` in raw MCP requests (works for any MCP client, not just FastMCP's own).
- `VersionFilter(version_gte=..., version_lt=...)` creates distinct API surfaces (e.g. a v1-only server and v2-only server sharing the same underlying `LocalProvider`) — including through mounted child servers.
- **You cannot mix versioned and unversioned components under the same name** — FastMCP raises at registration time. Decide once per component identifier.
- Version comparison is PEP 440-aware for numeric-looking versions (`"1.9" < "1.10"`, not lexicographic) and falls back to string comparison for other schemes (ISO dates sort correctly).
- Migration pattern: assign an initial version to an existing unversioned component, add the new version alongside it, let clients pick up the new highest version automatically, then remove the old version once migrated.

**When this is worth it:** only when you genuinely need multiple API surfaces from one server (public API versioning). For a typical internal or single-consumer MCP server, skip it — it adds a real constraint (the versioned/unversioned exclusivity rule) for no benefit.
