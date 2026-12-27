# FastMCP 3.0 Provider Patterns (Python)

"Providers" are FastMCP's abstraction for *where components come from* — decorators are just the default (`LocalProvider`). Reach for a custom provider when tools/resources/prompts should be sourced dynamically rather than declared statically in code.

## When to use a custom/alternate provider

- Database-backed or admin-configurable tools (tools defined in a DB, exposed dynamically)
- API-backed resources (fetch content from an external service on demand)
- Config-driven components (load from YAML/JSON at startup)
- Multi-tenant systems (different users see different tools)
- Plugin systems (third-party code registers components at runtime)

**Providers vs. middleware:** providers *source* components (where do tools come from); middleware intercepts *requests* (logging, rate limiting, auth decisions). Prefer providers for sourcing, middleware for per-request policy — mixing the two responsibilities makes both harder to reason about.

## Custom providers — the interface

Implement the protected `_list_*` methods (public `list_*` handle transforms automatically):

```python
from fastmcp.server.providers import Provider

class MyProvider(Provider):
    async def _list_tools(self) -> Sequence[Tool]: ...
    async def _list_resources(self) -> Sequence[Resource]: ...
    async def _list_prompts(self) -> Sequence[Prompt]: ...
```

Build components from plain functions via `Tool.from_function(fn, name=..., description=...)` (same pattern for `Resource`/`Prompt`). For providers needing setup/teardown (DB connections, HTTP clients), override `lifespan` as an `@asynccontextmanager` — FastMCP calls it on server startup/shutdown.

Register with `providers=[...]` at construction or `mcp.add_provider(...)` after.

## FileSystemProvider — file-per-component convention

Scans a directory for `.py` files and auto-registers functions marked with standalone `@tool`/`@resource`/`@prompt` decorators (not the server-bound `@mcp.tool` form) — no import coupling between server file and component files, similar in spirit to file-based routing conventions. Supports `reload=True` for dev-time re-scanning (real overhead — dev only, never production). Files without decorators are silently skipped; failed imports log a warning and don't block server startup.

Useful when a team wants to add tools without touching a central server file, at the cost of an implicit file-scanning convention instead of explicit registration.

## SkillsDirectoryProvider — expose Claude Code / agent skills over MCP

Exposes skill directories (the harness's default skills directory) as MCP resources under a `skill://` URI scheme — main file, a synthetic `_manifest` resource (file list with sizes/SHA256 hashes), and supporting files. Vendor subclasses exist for the common agent tools (`ClaudeSkillsProvider`, `CursorSkillsProvider`, `CodexSkillsProvider`, etc.) pointing at their default skill directories.

Relevant if a project wants to make its own skills directory (or this vault's `library/skills/`) queryable/downloadable via MCP — e.g. an MCP server that lets another tool `list_skills()` / `download_skill()` from a shared skills directory. `supporting_files="template"` (default) keeps `list_resources()` compact by requiring a manifest read before fetching supporting files; `supporting_files="resources"` flattens everything into the initial listing instead.

**Note for this vault's own use case:** this is the FastMCP-native way to build the "browse/search/query the vault through MCP" pattern that a few other library skills (e.g. swarmvault's `mcp` subcommand, rejected as a standalone tool) also aim at — worth knowing about if a future `library`-exposing MCP server is ever built here.
