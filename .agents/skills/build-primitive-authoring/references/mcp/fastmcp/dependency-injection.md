# FastMCP 3.0 Dependency Injection (Python)

FastMCP's DI system (powered by [Docket](https://github.com/chrisguidry/docket)) lets tools/resources/prompts declare runtime values as parameter defaults instead of threading context through every call. Dependency parameters are automatically excluded from the MCP schema clients see — this is purely a server-side mechanism.

## Basic pattern

```python
from fastmcp import FastMCP
from fastmcp.server.context import Context

mcp = FastMCP("Demo")

@mcp.tool
async def my_tool(query: str, ctx: Context) -> str:
    await ctx.info(f"Processing: {query}")
    return f"Results for: {query}"
```

The client only sees `query`. `ctx` is injected because of its `Context` type annotation. Equivalent explicit form: `ctx: Context = CurrentContext()`.

## Built-in dependencies

| Dependency | Injection form | Function form | Notes |
|---|---|---|---|
| MCP Context | `ctx: Context` | `get_context()` | Logging, progress, resource access, sampling |
| Server instance | `CurrentFastMCP()` | `get_server()` | Introspection / server-level config |
| HTTP request | `CurrentRequest()` | `get_http_request()` | Raises `RuntimeError` outside HTTP transport |
| HTTP headers | `CurrentHeaders()` | `get_http_headers()` | Graceful empty-dict fallback outside HTTP — safer than raw request when transport varies |
| Access token | `CurrentAccessToken()` | `get_access_token()` | Injection form raises if unauthenticated; function form returns `None` |
| Single token claim | `TokenClaim("oid")` | — | Extracts one claim (e.g. Azure `oid`, `sub`, `email`) without pulling the full token object; raises listing available claims if missing |
| Background task plumbing | `CurrentDocket()`, `CurrentWorker()`, `Progress()` | — | Requires `pip install 'fastmcp[tasks]'`; only inside `@mcp.tool(task=True)` |

## Custom dependencies with `Depends()`

```python
from fastmcp.dependencies import Depends

def get_config() -> dict:
    return {"api_url": "https://api.example.com", "timeout": 30}

@mcp.tool
async def fetch_data(query: str, config: dict = Depends(get_config)) -> str:
    return f"fetching '{query}' from {config['api_url']}"
```

- **Caching**: dependencies are cached per-request — if two parameters (directly or via nested deps) resolve the same `Depends()` callable, it only runs once per request.
- **Cleanup**: use an `@asynccontextmanager` instead of a plain function when the dependency needs teardown (DB connections, file handles, HTTP clients) — the `finally` block runs after the function completes, including on error.
- **Nesting**: dependencies can depend on other dependencies; FastMCP resolves order and applies caching across the whole tree.

```python
@asynccontextmanager
async def get_database():
    db = await connect_to_database()
    try:
        yield db
    finally:
        await db.close()

@mcp.tool
async def query_users(sql: str, db=Depends(get_database)) -> list:
    return await db.execute(sql)
```

## When this is worth reaching for

Standard MCP context access (logging, progress) is already covered by the `Context` object alone — don't add `Depends()` machinery for that. Reach for custom DI when a tool needs shared, request-scoped state (DB connections, API clients, per-tenant config) across multiple tools without re-plumbing it through every function signature by hand.
