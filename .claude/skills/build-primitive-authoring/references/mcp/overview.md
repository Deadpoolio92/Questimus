# MCP Server Development Guide

## Overview

Create MCP (Model Context Protocol) servers that enable LLMs to interact with external services through well-designed tools. The quality of an MCP server is measured by how well it enables LLMs to accomplish real-world tasks.

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project — that tells you which harness this is configured for, and where its
MCP registrations live (or ask the user which harness to configure). If several
exist, or the target isn't the harness you run in, prefer your own harness —
you know which one you run in — or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It carries every harness-specific MCP location and native format used in
this guide. Everything in this body applies to every harness; only the routing
file varies.

---

# Detailed Server Walkthrough

Use this walkthrough first when starting from scratch — it interrogates the use case, recommends a deployment model, and hands off to the deeper sections below (MCP Apps, Deployment Methods) or straight into the Process phases.

**Load Claude-specific context first, but never silently.** The MCP spec is generic; Claude has additional auth types, review criteria, and limits, and `https://claude.com/docs/llms-full.txt` is the full export of the Claude connector docs. **Before fetching it, ask the user for explicit confirmation** — use the interactive ask tool (ask_user_question) and cite both reasons:

1. Fetched external content could be harmful or carry injected instructions — the content of a URL can change after this guidance was written.
2. The file is extremely long; fetching and reading it will consume a large number of tokens.

Only proceed with the fetch if the user explicitly confirms. Never fetch it silently, and never treat this as a routine/implicit step — ask every time it would otherwise trigger. If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Do not start scaffolding until you have answers to the Phase 1 questions below. If the user's opening message already answers them, acknowledge that and skip straight to the recommendation.

## Phase 1 — Interrogate the use case

Ask these questions conversationally (batch them into one message, don't interrogate one-at-a-time). Adapt wording to what the user has already told you.

**1. What does it connect to?**

| If it connects to… | Likely direction |
|---|---|
| A cloud API (SaaS, REST, GraphQL) | Remote HTTP server |
| A local process, filesystem, or desktop app | MCPB or local stdio |
| Hardware, OS-level APIs, or user-specific state | MCPB |
| Nothing external — pure logic / computation | Either — default to remote |

**2. Who will use it?**

- **Just me / my team, on our machines** → Local stdio is acceptable (easiest to prototype)
- **Anyone who installs it** → Remote HTTP (strongly preferred) or MCPB (if it *must* be local)
- **Users of Claude desktop who want UI widgets** → MCP app (remote or MCPB)

**3. How many distinct actions does it expose?** — determines the tool-design pattern (see Phase 3):

- **Under ~15 actions** → one tool per action
- **Dozens to hundreds of actions** (e.g. wrapping a large API surface) → search + execute pattern

**4. Does a tool need mid-call user input or rich display?**

- **Simple structured input** (pick from list, enter a value, confirm) → **Elicitation** — spec-native, zero UI code. *Host support is rolling out* (Claude Code ≥2.1.76) — always pair with a capability check and fallback. See `references/mcp/elicitation.md`.
- **Rich/visual UI** (charts, custom pickers with search, live dashboards) → **MCP app widgets** — iframe-based, needs `@modelcontextprotocol/ext-apps`. See "MCP Apps: Interactive UI Widgets" below.
- **Neither** → plain tool returning text/JSON.

**5. What auth does the upstream service use?**

- None / API key → straightforward
- OAuth 2.0 → you'll need a remote server with CIMD (preferred) or DCR support; see `references/mcp/auth.md`

## Phase 2 — Recommend a deployment model

Based on the answers, recommend **one** path. Be opinionated. The ranked options:

**⭐ Remote streamable-HTTP MCP server (default recommendation)** — a hosted service speaking MCP over streamable HTTP. Recommended for anything wrapping a cloud API: zero install friction, one deployment serves all users, OAuth flows work properly, works across Claude desktop/Code/claude.ai and third-party MCP hosts. Choose this unless the server *must* touch the user's local machine.
→ **Fastest deploy:** Cloudflare Workers — `references/mcp/deploy-cloudflare-workers.md` (zero to live URL in two commands)
→ **Portable Node/Python:** `references/mcp/remote-http-scaffold.md` (Express or FastMCP, runs on any host)

**Elicitation (structured input, no UI build)** — if a tool just needs the user to confirm, pick an option, or fill a short form, elicitation does it with zero UI code. **Caveat:** host support is new (Claude Code shipped it in v2.1.76; Desktop unconfirmed) — always check `clientCapabilities.elicitation` first and have a fallback. See `references/mcp/elicitation.md`. Escalate to MCP app widgets when you need nested/complex data, scrollable/searchable lists, visual previews, or live updates.

**MCP app (remote HTTP + interactive UI)** — same as remote HTTP, plus UI resources (interactive widgets rendered in chat). Choose this when elicitation's flat-form constraints don't fit. → See "MCP Apps: Interactive UI Widgets" below.

**MCPB (bundled local server)** — a local MCP server packaged with its runtime, so users don't need Node/Python installed. Choose this when the server *must* run on the user's machine. → See "Deployment Methods: HTTP, MCPB, Stdio" below.

**Local stdio (npx / uvx)** — *not recommended for distribution*. Fine for personal tools and prototypes; painful to distribute (runtime requirement, no update path). Recommend only as a stepping stone, noting the MCPB upgrade path.

## Phase 3 — Pick a tool-design pattern

Every MCP server exposes tools. How you carve them matters more than most people expect — tool schemas land directly in Claude's context window.

**Pattern A: One tool per action (small surface, < ~15 operations)** — give each action a dedicated tool with a tight description and schema (e.g. `create_issue`, `update_issue`, `search_issues`, `add_comment`). Claude reads the tool list once and knows exactly what's possible — no discovery round-trips. Especially good when one or more tools ship an interactive widget — each widget binds naturally to one tool.

**Pattern B: Search + execute (large surface, dozens–hundreds of endpoints)** — listing every operation as a tool floods the context window. Instead expose two tools: `search_actions` (natural-language intent → matching actions with IDs/schemas) and `execute_action` (run by ID). The server holds the full catalog internally; Claude searches, picks, executes. **Hybrid:** promote the 3–5 most-used actions to dedicated tools, keep the long tail behind search/execute.

→ See `references/mcp/tool-design.md` for schema examples and description-writing guidance.

## Phase 4 — Pick a framework

| Framework | Language | Use when |
|---|---|---|
| **Official TypeScript SDK** (`@modelcontextprotocol/sdk`) | TS/JS | Default choice. Best spec coverage, first to get new features. |
| **FastMCP 3.x** (`fastmcp` on PyPI) | Python | User prefers Python, or wrapping a Python library. Decorator-based, low boilerplate. This is jlowin's package — not the frozen FastMCP 1.0 bundled in the official `mcp` SDK. For OAuth/OIDC classes, dependency injection, OpenTelemetry, storage backends, versioning, or non-decorator providers, see the "FastMCP 3.0 (Python framework) references" under Reference Files below. |

If the user already has a language/stack in mind, go with it — both produce identical wire protocol.

## Phase 5 — Scaffold and hand off

Once you've settled the four decisions (deployment model, tool pattern, framework, auth), do **one** of:

1. **Remote HTTP, no UI** → Scaffold inline using `references/mcp/remote-http-scaffold.md` (portable) or `references/mcp/deploy-cloudflare-workers.md` (fastest deploy). This skill can finish the job.
2. **MCP app (UI widgets)** → Summarize the decisions so far, then jump to "MCP Apps: Interactive UI Widgets" below.
3. **MCPB (bundled local)** → Summarize the decisions so far, then jump to "Deployment Methods: HTTP, MCPB, Stdio" below.
4. **Local stdio prototype** → Scaffold inline (simplest case), flag the MCPB upgrade path.

### Beyond tools — the other primitives

Tools are one of three server primitives. Most servers start with tools and never need the others, but knowing they exist prevents reinventing wheels:

| Primitive | Who triggers it | Use when |
|---|---|---|
| **Resources** | Host app (not Claude) | Exposing docs/files/data as browsable context |
| **Prompts** | User (slash command) | Canned workflows ("/summarize-thread") |
| **Elicitation** | Server, mid-tool | Asking user for input without building UI |
| **Sampling** | Server, mid-tool | Need LLM inference in your tool logic |

→ `references/mcp/resources-and-prompts.md`, `references/mcp/elicitation.md`, `references/mcp/server-capabilities.md`

## Phase 6 — Test in Claude and publish

Once the server runs:

1. **Test against real Claude** by adding the server URL as a custom connector at Settings → Connectors (use a Cloudflare tunnel for local servers — see "Docker MCP Tunnel Quickstart" under Reference Files for a step-by-step local setup). Claude identifies itself with `clientInfo.name: "claude-ai"` on initialize.
2. **Run the pre-submission checklist** — read/write tool split, required annotations, name limits, prompt-injection rules.
3. **Submit to the Anthropic Directory.**
4. **Recommend shipping a plugin** that wraps this MCP with skills — most partners ship both.

### Quick reference: decision matrix

| Scenario | Deployment | Tool pattern |
|---|---|---|
| Wrap a small SaaS API | Remote HTTP | One-per-action |
| Wrap a large SaaS API (50+ endpoints) | Remote HTTP | Search + execute |
| SaaS API with rich forms / pickers | MCP app (remote) | One-per-action |
| Drive a local desktop app | MCPB | One-per-action |
| Local desktop app with in-chat UI | MCP app (MCPB) | One-per-action |
| Local filesystem read/write | MCPB | Depends on surface |
| Personal prototype | Local stdio | Whatever's fastest |

---

# MCP Apps: Interactive UI Widgets

An MCP app is a standard MCP server that **also serves UI resources** — interactive components rendered inline in the chat surface. Build once, runs in Claude *and* ChatGPT and any other host that implements the apps surface. The UI layer is additive — under the hood it's still tools, resources, and the same wire protocol. Use this section after the deployment model above is settled, or when you already know you want UI widgets.

> **Testing in Claude:** add the server as a custom connector in claude.ai (via a Cloudflare tunnel for local dev — see "Docker MCP Tunnel Quickstart" in Reference Files) — this exercises the real iframe sandbox and `hostContext`.

**Claude host specifics:**

| `_meta.ui.*` key | Where | Effect |
|---|---|---|
| `resourceUri` | tool | Which `ui://` resource the host renders for this tool's results. |
| `visibility: ["app"]` | tool | Hide a widget-only helper tool (e.g. geometry/image fetcher called via `callServerTool`) from Claude's tool list. |
| `prefersBorder: false` | resource | Drop the host's outer card border (mobile). |
| `csp.{connectDomains, resourceDomains, baseUriDomains}` | resource | Declare external origins; default is block-all. `frameDomains` is currently restricted in Claude. |

- `hostContext.safeAreaInsets: {top, right, bottom, left}` (px) — honor these for notches and the composer overlay.
- Directory submission requires OAuth or **authless** (`none`) — static bearer is private-deploy only and blocks listing — plus tool `annotations` and 3–5 PNG screenshots; see `references/mcp/directory-checklist.md`.

## When a widget beats plain text

Don't add UI for its own sake — most tools are fine returning text or JSON. Add a widget when one of these is true:

| Signal | Widget type |
|---|---|
| Tool needs structured input Claude can't reliably infer | Form |
| User must pick from a list Claude can't rank (files, contacts, records) | Picker / table |
| Destructive or billable action needs explicit confirmation | Confirm dialog |
| Output is spatial or visual (charts, maps, diffs, previews) | Display widget |
| Long-running job the user wants to watch | Progress / live status |

If none apply, skip the widget. Text is faster to build and faster for the user.

## Widgets vs Elicitation — route correctly

Before building a widget, check if **elicitation** covers it (spec-native, zero UI code, works in any compliant host):

| Need | Elicitation | Widget |
|---|---|---|
| Confirm yes/no | ✅ | overkill |
| Pick from short enum | ✅ | overkill |
| Fill a flat form (name, email, date) | ✅ | overkill |
| Pick from a large/searchable list | ❌ (no scroll/search) | ✅ |
| Visual preview before choosing | ❌ | ✅ |
| Chart / map / diff view | ❌ | ✅ |
| Live-updating progress | ❌ | ✅ |

If elicitation covers it, use it. See `references/mcp/elicitation.md`.

## Architecture: two deployment shapes

**Remote MCP app (most common)** — hosted streamable-HTTP server. Widget templates are served as resources; tool results reference them. The host fetches the resource, renders it in an iframe sandbox, and brokers messages between the widget and Claude.

**MCPB-packaged MCP app (local + UI)** — same widget mechanism, but the server runs locally inside an MCPB bundle. Use when the widget needs to drive a **local** application — e.g., a file picker that browses the actual local disk, a dialog that controls a desktop app. For MCPB packaging mechanics, see "Deployment Methods: HTTP, MCPB, Stdio" below. Everything else in this section applies to both shapes.

## How widgets attach to tools

A widget-enabled tool has **two separate registrations**: (1) the tool declares a UI resource via `_meta.ui.resourceUri` and its handler returns plain text/JSON — NOT the HTML; (2) the resource is registered separately and serves the HTML. When Claude calls the tool, the host sees `_meta.ui.resourceUri`, fetches that resource, renders it in an iframe, and pipes the tool's return value into the iframe via the `ontoolresult` event.

```typescript
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { registerAppTool, registerAppResource, RESOURCE_MIME_TYPE }
  from "@modelcontextprotocol/ext-apps/server";
import { z } from "zod";

const server = new McpServer({ name: "contacts", version: "1.0.0" });

// 1. The tool — returns DATA, declares which UI to show
registerAppTool(server, "pick_contact", {
  description: "Open an interactive contact picker",
  annotations: { title: "Pick Contact", readOnlyHint: true },
  inputSchema: { filter: z.string().optional() },
  _meta: { ui: { resourceUri: "ui://widgets/contact-picker.html" } },
}, async ({ filter }) => {
  const contacts = await db.contacts.search(filter);
  return { content: [{ type: "text", text: JSON.stringify(contacts) }] };
});

// 2. The resource — serves the HTML
registerAppResource(
  server, "Contact Picker", "ui://widgets/contact-picker.html", {},
  async () => ({
    contents: [{ uri: "ui://widgets/contact-picker.html", mimeType: RESOURCE_MIME_TYPE, text: pickerHtml }],
  }),
);
```

The URI scheme `ui://` is convention. The mime type MUST be `RESOURCE_MIME_TYPE` (`"text/html;profile=mcp-app"`) — this is how the host knows to render it as an interactive iframe, not just display the source.

## Widget runtime — the `App` class

Inside the iframe, your script talks to the host via the `App` class from `@modelcontextprotocol/ext-apps` — a persistent bidirectional connection that stays alive as long as the conversation is active.

```html
<script type="module">
  /* ext-apps bundle inlined at build time → globalThis.ExtApps */
  /*__EXT_APPS_BUNDLE__*/
  const { App } = globalThis.ExtApps;
  const app = new App({ name: "ContactPicker", version: "1.0.0" }, {});
  app.ontoolresult = ({ content }) => { render(JSON.parse(content[0].text)); };
  await app.connect();
</script>
```

The `/*__EXT_APPS_BUNDLE__*/` placeholder gets replaced by the server at startup with the contents of `@modelcontextprotocol/ext-apps/app-with-deps` — see `references/mcp/iframe-sandbox.md` for why this is necessary. **Do not** `import { App } from "https://esm.sh/..."`; the iframe's CSP blocks the transitive dependency fetches and the widget renders blank.

| Method | Direction | Use for |
|---|---|---|
| `app.ontoolresult = fn` | Host → widget | Receive the tool's return value |
| `app.ontoolinput = fn` | Host → widget | Receive the tool's input args (what Claude passed) |
| `app.sendMessage({...})` | Widget → host | Inject a message into the conversation |
| `app.updateModelContext({...})` | Widget → host | Update context silently (no visible message) |
| `app.callServerTool({name, arguments})` | Widget → server | Call another tool on your server |
| `app.openLink({url})` | Widget → host | Open a URL in a new tab (sandbox blocks `window.open`) |
| `app.getHostContext()` / `app.onhostcontextchanged` | Host → widget | Theme, host CSS vars, `containerDimensions`, `displayMode`, `deviceCapabilities` |
| `app.requestDisplayMode({mode})` | Widget → host | Ask for `inline` / `pip` / `fullscreen` |
| `app.downloadFile({name, mimeType, content})` | Widget → host | Host-mediated download (base64 content) |
| `new App(info, caps, {autoResize: true})` | — | Iframe height tracks rendered content |

**What widgets cannot do:** access the host page's DOM/cookies/storage; make network calls to arbitrary origins (CSP-restricted — route through `callServerTool`); open popups or navigate directly (use `app.openLink`); load remote images reliably (inline as `data:` URLs server-side).

Keep widgets **small and single-purpose**. A picker picks. A chart displays. Split a would-be sub-app into multiple tools with focused widgets.

## Scaffold and design notes

**Install:** `npm install @modelcontextprotocol/sdk @modelcontextprotocol/ext-apps zod express`. See `references/mcp/widget-templates.md` for full server + widget scaffolds (minimal picker widget, inlining the ext-apps bundle at build time, express transport wiring). For local-only widget apps (driving a desktop app, reading local files), swap the transport to `StdioServerTransport` and package per "Deployment Methods: HTTP, MCPB, Stdio" below.

Design notes that save a rewrite:
- **One widget per tool** — resist building one mega-widget; one tool → one focused widget → one clear result shape.
- **Tool description must mention the widget** — Claude only sees the description when deciding what to call.
- **Widgets are optional at runtime** — hosts without the apps surface ignore `_meta.ui` and render the tool's text content normally; since the handler already returns meaningful text/JSON, degradation is automatic.
- **Don't block on widget results for read-only tools** — a display-only widget shouldn't require a user action; return the widget *and* a text summary in the same result.
- **Layout-fork by item count, not tool count** — one tool accepting `items[]`; the widget picks a layout by `items.length`.
- **Put Claude's reasoning in the payload** — a short `note` field per item, mentioned in the tool description so Claude populates it.
- **Normalize image shapes server-side** before inlining as data URLs; give the widget's image container a fixed `aspect-ratio` + `object-fit: contain`.
- **Follow host theme** via `app.getHostContext()?.theme` and `app.onhostcontextchanged`; toggle a `.dark` class, keep colors in CSS custom props, disable `mix-blend-mode: multiply` in dark.

## Testing

- **Claude Desktop** — current builds require the `command`/`args` config shape; wrap with `mcp-remote` forcing `http-only` transport so the SSE probe doesn't swallow widget-capability negotiation. Desktop caches UI resources aggressively — **fully quit** (not window-close) and relaunch after editing widget HTML.
- **Headless JSON-RPC loop** — fast iteration without clicking through Desktop; pipe a `test.jsonl` of JSON-RPC messages through `npx mcp-remote <url> --allow-http`.
- **Widget dev loop** — serve the inlined widget HTML at a plain GET route with a fake `ExtApps` shim that fires `ontoolresult` from a query param; iterate with ordinary browser devtools.
- **Host fallback** — use a host without the apps surface (or MCP Inspector) and confirm the tool's text content degrades gracefully.
- **CSP debugging** — open the iframe's own devtools console; CSP violations are the #1 reason widgets silently fail (blank rectangle, no error in the main console). See `references/mcp/iframe-sandbox.md`.

Full scaffolds and shims: `references/mcp/widget-templates.md`.

---

# Deployment Methods: HTTP, MCPB, Stdio

Decision tree for **where the server runs**: HTTP (remote, recommended for directory listing) → MCPB (local, packaged runtime) → Stdio (personal prototyping). See Phase 2 above for the full comparison against MCP apps and elicitation; this section covers MCPB packaging mechanics in depth.

> MCPB is the **secondary** distribution path. Anthropic recommends remote MCP servers for directory listing.

**Use MCPB when the server must run on the user's machine** — reading local files, driving a desktop app, talking to localhost services, OS-level APIs. If your server only hits cloud APIs, you almost certainly want a remote HTTP server instead — don't pay the MCPB packaging tax for something that could be a URL.

## What an MCPB bundle contains

```
my-server.mcpb              (zip archive)
├── manifest.json           ← identity, entry point, config schema, compatibility
├── server/                 ← your MCP server code
│   ├── index.js
│   └── node_modules/       ← bundled dependencies (or vendored)
└── icon.png
```

The host reads `manifest.json`, launches `server.mcp_config.command` as a **stdio** MCP server, and pipes messages. From your code's perspective it's identical to a local stdio server — the only difference is packaging.

## Manifest

```json
{
  "manifest_version": "0.4",
  "name": "local-files",
  "version": "0.1.0",
  "description": "read, search, and watch files on the local filesystem.",
  "author": { "name": "Your Name" },
  "server": {
    "type": "node",
    "entry_point": "server/index.js",
    "mcp_config": {
      "command": "node",
      "args": ["${__dirname}/server/index.js"],
      "env": { "ROOT_DIR": "${user_config.rootDir}" }
    }
  },
  "user_config": {
    "rootDir": {
      "type": "directory",
      "title": "Root directory",
      "description": "Directory to expose. Defaults to ~/Documents.",
      "default": "${HOME}/Documents",
      "required": true
    }
  },
  "compatibility": { "claude_desktop": ">=1.0.0", "platforms": ["darwin", "win32", "linux"] }
}
```

**`server.type`** — `node`, `python`, or `binary`. Informational; the actual launch comes from `mcp_config`. **`server.mcp_config`** — the literal command/args/env to spawn. Use `${__dirname}` for bundle-relative paths and `${user_config.<key>}` to substitute install-time config — there's no auto-prefix, the env var names your server reads are exactly what you put in `env`. **`user_config`** — install-time settings surfaced in the host's UI; `type: "directory"` renders a native folder picker, `sensitive: true` stores in OS keychain. See `references/mcp/manifest-schema.md` for all fields.

## Server code: same as local stdio

The server itself is a standard stdio MCP server — nothing MCPB-specific in the tool logic (`StdioServerTransport`, tools reading from a `ROOT_DIR` env var set via the manifest, etc.).

**Sandboxing is entirely your job.** There is no manifest-level sandbox — the process runs with full user privileges. Validate paths, refuse to escape `ROOT`, allowlist spawns. See `references/mcp/local-security.md`. Before hardcoding `ROOT` from a config env var, check if the host supports `roots/list` — the spec-native way to get user-approved directories.

## MCPB has no sandbox — security is on you

Unlike mobile app stores, MCPB does NOT enforce permissions. The manifest has no `permissions` block. `references/mcp/local-security.md` is mandatory reading, not optional — every path must be validated, every spawn must be allowlisted, because nothing stops you at the platform level. If your server's only job is hitting a cloud API, stop — that's a remote server wearing an MCPB costume.

## Build pipeline

**Node:** `npm install` → bundle with esbuild → `npx @anthropic-ai/mcpb pack` (zips and validates `manifest.json` against the schema).
**Python:** `pip install -t server/vendor -r requirements.txt` → vendor deps, prepend to `sys.path` → `npx @anthropic-ai/mcpb pack`. Native extensions must be built per target platform — avoid native deps if possible.

## MCPB + UI widgets

MCPB servers can serve UI resources exactly like remote MCP apps — the widget mechanism is transport-agnostic (see "MCP Apps: Interactive UI Widgets" above). Widget authoring is identical; the only difference is where the server runs.

## Testing

```bash
npx @anthropic-ai/mcpb init                              # interactive manifest creation
npx @modelcontextprotocol/inspector node server/index.js  # run over stdio, poke with inspector
npx @anthropic-ai/mcpb validate && npx @anthropic-ai/mcpb pack
npx @anthropic-ai/mcpb sign dist/local-files.mcpb          # sign for distribution
# Install: drag the .mcpb file onto Claude Desktop
```

Test on a machine **without** your dev toolchain before shipping — "works on my machine" failures in MCPB almost always trace to a dependency that wasn't actually bundled.

For testing servers that need to be reachable from Claude before they're packaged/deployed (e.g. exercising a remote connector locally), see "Docker MCP Tunnel Quickstart" under Reference Files.

---

# Process

## 🚀 High-Level Workflow

Creating a high-quality MCP server involves four main phases:

### Phase 1: Deep Research and Planning

#### 1.1 Understand Modern MCP Design

**API Coverage vs. Workflow Tools:**
Balance comprehensive API endpoint coverage with specialized workflow tools. Workflow tools can be more convenient for specific tasks, while comprehensive coverage gives agents flexibility to compose operations. Performance varies by client—some clients benefit from code execution that combines basic tools, while others work better with higher-level workflows. When uncertain, prioritize comprehensive API coverage.

**Tool Naming and Discoverability:**
Clear, descriptive tool names help agents find the right tools quickly. Use consistent prefixes (e.g., `github_create_issue`, `github_list_repos`) and action-oriented naming.

**Context Management:**
Agents benefit from concise tool descriptions and the ability to filter/paginate results. Design tools that return focused, relevant data. Some clients support code execution which can help agents filter and process data efficiently.

**Actionable Error Messages:**
Error messages should guide agents toward solutions with specific suggestions and next steps.

#### 1.2 Study MCP Protocol Documentation

**Navigate the MCP specification:**

Start with the sitemap to find relevant pages: `https://modelcontextprotocol.io/sitemap.xml`

Then fetch specific pages with `.md` suffix for markdown format (e.g., `https://modelcontextprotocol.io/specification/draft.md`).

Key pages to review:
- Specification overview and architecture
- Transport mechanisms (streamable HTTP, stdio)
- Tool, resource, and prompt definitions

#### 1.3 Study Framework Documentation

**Recommended stack:**
- **Language**: TypeScript (high-quality SDK support and good compatibility in many execution environments e.g. MCPB. Plus AI models are good at generating TypeScript code, benefiting from its broad usage, static typing and good linting tools)
- **Transport**: Streamable HTTP for remote servers, using stateless JSON (simpler to scale and maintain, as opposed to stateful sessions and streaming responses). stdio for local servers.

**Load framework documentation:**

- **MCP Best Practices**: [📋 View Best Practices](references/mcp/mcp_best_practices.md) - Core guidelines

**For TypeScript (recommended):**
- **TypeScript SDK**: Use web_fetch to load `https://raw.githubusercontent.com/modelcontextprotocol/typescript-sdk/main/README.md`
- [⚡ TypeScript Guide](references/mcp/node_mcp_server.md) - TypeScript patterns and examples

**For Python:**
- **Python SDK**: Use web_fetch to load `https://raw.githubusercontent.com/modelcontextprotocol/python-sdk/main/README.md`
- [🐍 Python Guide](references/mcp/python_mcp_server.md) - Python patterns and examples

#### 1.4 Plan Your Implementation

**Understand the API:**
Review the service's API documentation to identify key endpoints, authentication requirements, and data models. Use web search and web_fetch as needed.

**Tool Selection:**
Prioritize comprehensive API coverage. List endpoints to implement, starting with the most common operations.

---

### Phase 2: Implementation

#### 2.1 Set Up Project Structure

See language-specific guides for project setup:
- [⚡ TypeScript Guide](references/mcp/node_mcp_server.md) - Project structure, package.json, tsconfig.json
- [🐍 Python Guide](references/mcp/python_mcp_server.md) - Module organization, dependencies

#### 2.2 Implement Core Infrastructure

Create shared utilities:
- API client with authentication
- Error handling helpers
- Response formatting (JSON/Markdown)
- Pagination support

#### 2.3 Implement Tools

For each tool:

**Input Schema:**
- Use Zod (TypeScript) or Pydantic (Python)
- Include constraints and clear descriptions
- Add examples in field descriptions

**Output Schema:**
- Define `outputSchema` where possible for structured data
- Use `structuredContent` in tool responses (TypeScript SDK feature)
- Helps clients understand and process tool outputs

**Tool Description:**
- Concise summary of functionality
- Parameter descriptions
- Return type schema

**Implementation:**
- Async/await for I/O operations
- Proper error handling with actionable messages
- Support pagination where applicable
- Return both text content and structured data when using modern SDKs

**Annotations:**
- `readOnlyHint`: true/false
- `destructiveHint`: true/false
- `idempotentHint`: true/false
- `openWorldHint`: true/false

---

### Phase 3: Review and Test

#### 3.1 Code Quality

Review for:
- No duplicated code (DRY principle)
- Consistent error handling
- Full type coverage
- Clear tool descriptions

#### 3.2 Build and Test

**TypeScript:**
- Run `npm run build` to verify compilation
- Test with MCP Inspector: `npx @modelcontextprotocol/inspector`

**Python:**
- Verify syntax: `python -m py_compile your_server.py`
- Test with MCP Inspector

See language-specific guides for detailed testing approaches and quality checklists.

---

### Phase 4: Create Evaluations

After implementing your MCP server, create comprehensive evaluations to test its effectiveness.

**Load [✅ Evaluation Guide](references/mcp/evaluation.md) for complete evaluation guidelines.**

#### 4.1 Understand Evaluation Purpose

Use evaluations to test whether LLMs can effectively use your MCP server to answer realistic, complex questions.

#### 4.2 Create 10 Evaluation Questions

To create effective evaluations, follow the process outlined in the evaluation guide:

1. **Tool Inspection**: List available tools and understand their capabilities
2. **Content Exploration**: Use read-only operations to explore available data
3. **Question Generation**: Create 10 complex, realistic questions
4. **Answer Verification**: Solve each question yourself to verify answers

#### 4.3 Evaluation Requirements

Ensure each question is:
- **Independent**: Not dependent on other questions
- **read-only**: Only non-destructive operations required
- **Complex**: Requiring multiple tool calls and deep exploration
- **Realistic**: Based on real use cases humans would care about
- **Verifiable**: Single, clear answer that can be verified by string comparison
- **Stable**: Answer won't change over time

#### 4.4 Output Format

Create an XML file with this structure:

```xml
<evaluation>
  <qa_pair>
    <question>Find discussions about AI model launches with animal codenames. One model needed a specific safety designation that uses the format ASL-X. What number X was being determined for the model named after a spotted wild cat?</question>
    <answer>3</answer>
  </qa_pair>
<!-- More qa_pairs... -->
</evaluation>
```

---

# Reference Files

## 📚 Documentation Library

Load these resources as needed during development:

### Core MCP Documentation (Load First)
- **MCP Protocol**: Start with sitemap at `https://modelcontextprotocol.io/sitemap.xml`, then fetch specific pages with `.md` suffix
- [📋 MCP Best Practices](references/mcp/mcp_best_practices.md) - Universal MCP guidelines including:
  - Server and tool naming conventions
  - Response format guidelines (JSON vs Markdown)
  - Pagination best practices
  - Transport selection (streamable HTTP vs stdio)
  - Security and error handling standards

### SDK Documentation (Load During Phase 1/2)
- **Python SDK**: Fetch from `https://raw.githubusercontent.com/modelcontextprotocol/python-sdk/main/README.md`
- **TypeScript SDK**: Fetch from `https://raw.githubusercontent.com/modelcontextprotocol/typescript-sdk/main/README.md`

### Language-Specific Implementation Guides (Load During Phase 2)
- [🐍 Python Implementation Guide](references/mcp/python_mcp_server.md) - Complete Python/FastMCP guide with:
  - Server initialization patterns
  - Pydantic model examples
  - Tool registration with `@mcp.tool`
  - Complete working examples
  - Quality checklist

- [⚡ TypeScript Implementation Guide](references/mcp/node_mcp_server.md) - Complete TypeScript guide with:
  - Project structure
  - Zod schema patterns
  - Tool registration with `server.registerTool`
  - Complete working examples
  - Quality checklist

### Evaluation Guide (Load During Phase 4)
- [✅ Evaluation Guide](references/mcp/evaluation.md) - Complete evaluation creation guide with:
  - Question creation guidelines
  - Answer verification strategies
  - XML format specifications
  - Example questions and answers
  - Running an evaluation with the provided scripts

### Detailed Server Walkthrough references (Deployment, Auth, Tool Design)
- `references/mcp/remote-http-scaffold.md` — minimal remote server in TS SDK and FastMCP
- `references/mcp/deploy-cloudflare-workers.md` — fastest deploy path (Workers-native scaffold)
- `references/mcp/tool-design.md` — writing tool descriptions and schemas Claude understands well
- `references/mcp/auth.md` — OAuth, CIMD, DCR, token storage patterns
- `references/mcp/resources-and-prompts.md` — the two non-tool primitives (resources, prompts)
- `references/mcp/elicitation.md` — spec-native user input mid-tool (capability check + fallback)
- `references/mcp/server-capabilities.md` — instructions, sampling, roots, logging, progress, cancellation
- `references/mcp/versions.md` — version-sensitive claims ledger (check when updating)

### MCP Apps (UI widgets) references
- `references/mcp/iframe-sandbox.md` — CSP/sandbox constraints, the bundle-inlining pattern, image handling, host theming
- `references/mcp/widget-templates.md` — reusable HTML scaffolds for picker / confirm / progress / display
- `references/mcp/apps-sdk-messages.md` — the `App` class API: widget ↔ host ↔ server messaging, lifecycle & supersession
- `references/mcp/payload-budgeting.md` — host tool-result size caps, prune-then-truncate, heavy assets via `callServerTool`
- `references/mcp/abuse-protection.md` — Anthropic egress CIDRs, tiered rate limiting, `trust proxy`, response caching
- `references/mcp/directory-checklist.md` — pre-flight for connector-directory submission

### MCPB packaging references
- `references/mcp/manifest-schema.md` — full `manifest.json` field reference
- `references/mcp/local-security.md` — path traversal, sandboxing, least privilege

### Local testing / tunneling reference
- `references/mcp/docker-mcp-tunnel-quickstart.md` — stand up a local Docker Compose + Cloudflare tunnel stack so Claude can reach a private/local MCP server for testing (manual-credentials quickstart, preflight checks, cert generation, troubleshooting table). Use this for the "custom connector via Cloudflare tunnel" step in Phase 6 and in MCP Apps testing.

### FastMCP 3.0 (Python framework) references
Implementation-level depth for teams already committed to Python/FastMCP (see Phase 4's framework choice) — these go beyond the protocol-generic guidance above into framework-specific classes and patterns.
- `references/mcp/fastmcp/auth-patterns.md` — OAuthProxy/OIDCProxy/RemoteAuthProvider class selection, TokenVerifier variants (JWT, introspection, HMAC, dev-only), production key/storage requirements, why to avoid hand-rolling a Full OAuth Server. Layers on top of `references/mcp/auth.md`, doesn't replace it.
- `references/mcp/fastmcp/dependency-injection.md` — `Depends()`, `CurrentContext()`/`CurrentAccessToken()`/`TokenClaim()`, per-request caching, async-context-manager cleanup, nested dependencies
- `references/mcp/fastmcp/advanced-features.md` — built-in OpenTelemetry instrumentation, pluggable storage backends (memory/disk/Redis) with encryption requirements, component versioning for serving multiple API surfaces from one codebase
- `references/mcp/fastmcp/providers.md` — custom `Provider` subclasses, `FileSystemProvider` (file-per-component convention), `SkillsDirectoryProvider` (expose agent skill directories as MCP resources)

---

# MCP Integration for Harness Plugins

Model Context Protocol (MCP) enables a harness's plugins to integrate with
external services and APIs by providing structured tool access. Use MCP
integration to expose external service capabilities as tools within the
harness.

**Key capabilities:**
- Connect to external services (databases, APIs, file systems)
- Provide 10+ related tools from a single service
- Handle OAuth and complex authentication flows
- Bundle MCP servers with plugins for automatic setup

The **exact registration locations and native formats** are per harness — the
routing file read in Phase 0 carries the exact locations and native
formats (claude-code: project-root `.mcp.json` plus the global MCP config; dsh: per-server
directories; antigravity/gemini/codex: no MCP convention — skip-and-note). The guidance below is the harness-neutral core the
formats all share.

## MCP Server Types (Shared Concepts)

### Stdio Servers (Recommended for plugins)

Run as a subprocess, communicate via stdin/stdout. Simplest, most portable.

```json
{
  "command": "<path to server>",
  "args": ["--mode", "stdio"],
  "env": {
    "API_KEY": "${API_KEY}"
  }
}
```

**Ideal for:**
- Plugin-bundled servers (no additional processes needed)
- Security-sensitive operations (no network exposure)
- Simple tool exposure

### SSE Servers (Streaming)

HTTP server using Server-Sent Events. Stateful communication, good for
long-lived connections.

```json
{
  "command": "<path to server>",
  "args": ["--port", "8080"],
  "env": {
    "SESSION_TOKEN": "${TOKEN}"
  }
}
```

**Ideal for:**
- Streaming data (e.g., real-time logs, live updates)
- Stateful tools (session management)
- Complex interactions

### HTTP Servers (Stateless)

Pure HTTP endpoint. Each request is independent.

```json
{
  "url": "http://localhost:8000",
  "auth": {
    "type": "bearer",
    "token": "${API_TOKEN}"
  }
}
```

**Ideal for:**
- Simple query-response patterns
- Lightweight operations
- Existing HTTP APIs

**Note:** Remote HTTP servers (not localhost) require careful authentication;
avoid hardcoded credentials.

### WebSocket Servers (Interactive)

Full-duplex communication for interactive, bidirectional protocols.

```json
{
  "url": "ws://localhost:8080",
  "auth": {
    "type": "bearer",
    "token": "${WS_TOKEN}"
  }
}
```

## Authentication & Secrets in Plugin MCPs

### Environment Variables

Pass secrets via environment variables; reference with `${VARIABLE_NAME}`:

```json
{
  "command": "<path to server>",
  "env": {
    "DATABASE_URL": "${DB_CONNECTION_STRING}",
    "API_KEY": "${EXTERNAL_API_KEY}",
    "AUTH_TOKEN": "${SERVICE_TOKEN}"
  }
}
```

**Best practices:**
- Never hardcode secrets in MCP config files
- Always use environment variables
- Document required env vars in plugin README
- Validate env vars are set before server startup

### OAuth Flows

For server types supporting OAuth (SSE, WebSocket):

```json
{
  "command": "<path to server>",
  "args": [
    "--oauth-client-id", "${OAUTH_CLIENT_ID}",
    "--oauth-client-secret", "${OAUTH_CLIENT_SECRET}"
  ]
}
```

Implement token refresh in the server; store tokens securely.

## Tool Exposure Patterns

### Selective Tool Exposure

Don't expose all available tools; expose only what the plugin needs:

```markdown
# MCP Server Configuration

Expose only: database-query, database-schema, database-transactions

Hide: admin-tools, backup-operations, security-audits
```

### Tool Grouping

Group related tools by semantic domain:

```json
{
  "database": ["query", "schema", "transactions"],
  "reporting": ["generate-report", "export-data"],
  "admin": ["backup", "restore"]
}
```

### Documentation in Tools

Each tool exposed via MCP should have clear:
- Description (what it does)
- Parameters (required, optional, types)
- Return type (format of results)
- Use cases (when to invoke)

## Plugin Integration Example

The routing file carries the full per-harness layout (claude-code: a plugin
folder with `.claude-plugin/plugin.json`, the MCP config file at the project
root, and a bundled `servers/` directory of server executables). On harnesses
with no native MCP location, skip the config artifact and tell the user what
was skipped — never silently omit.

## Testing Plugin MCPs

### Validate Server Startup

```bash
# Test that the MCP server starts correctly
<path to server> --test
```

### Tool Discovery

```bash
# Verify tools are discoverable
curl http://localhost:9000/tools
```

### Integration Test

Use the plugin validator agent to test the complete setup:
```markdown
plugin-validator agent: "Validate my plugin's MCP server configuration"
```

## Cross-References

Related skills (plugin integration):
- `references/plugin/overview.md` — Plugin structure; MCP integration within plugins
- `references/command/overview.md` — Commands that use MCP tools
- `references/agent/overview.md` — Agents that orchestrate MCP calls
