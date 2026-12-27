# Route: tickets & work items (Questimus)

Tickets are work items (type Ticket by default). Questimus specifics: identifier prefix `QUESTIMUS`.

## Read

```
node scripts/questimus.js get QUESTIMUS-123     # by identifier (or uuid)
node scripts/questimus.js list                  # all (per_page=1000 — projects fit in one call)
node scripts/questimus.js list --state Done --type Ticket --label SP-04 --priority high
node scripts/questimus.js list --assignee karol # assigned to Karol
node scripts/questimus.js subs <id>            # children — works on ANY work item, not only hierarchy items
node scripts/questimus.js search <query>       # name / sequence / identifier → prints uuid + name per row (use it to resolve fragments; short UUID prefixes 404 on get)
```
- `list` prints 7 tab-separated columns: **seq, state, type, priority, start_date, target_date, name** (empty column = unset).
- `subs` prints 4 columns: **seq, state-group, sub-issue count, name** — the count can read stale/0; confirm children via the rows themselves.
- `search` is workspace-wide: hits from other projects can appear in the results — `get` on those 403s (the token is project-scoped). Expected, not a token failure.

## Create a ticket

```
node scripts/questimus.js create --name "Title" --desc-md "**What:** …" --state Backlog --priority medium --type Ticket [--parent <id>] [--assignee karol|<uuid>] [--label …] [--start-date YYYY-MM-DD --due-date YYYY-MM-DD]
```
- **Search first** (dedupe) before creating.
- `--parent <id>` nests the new item under a parent (identifier or UUID, target validated). `--parent ""` is a usage error on create (nothing to clear) — omit the flag to leave it unset.
- `--assignee karol|<uuid>` assigns the item (`karol` shorthand or a user UUID).
- **Output shape:** `created <uuid> (<name>)` — **no identifier**. Resolve it via `get <uuid>` to learn the identifier before referencing the ticket anywhere (updates, description appends, relations).
- `--desc-md` converts markdown; `--desc-html` passes HTML through; **`--desc-file <path>` reads markdown from a file** (use it when the description contains quotes or special characters — shell quoting mangles `--desc-md`). **A create without any description is rejected by the server** (`Invalid HTML passed` 400) — always pass a description.
- Dates: `--start-date`/`--due-date` are optional, validated client-side as real calendar dates (YYYY-MM-DD — `2026-02-30` is rejected before any API call, exit 2). start after due is refused client-side **before** the API call (exit 2, nothing created; the create serializer also enforces it). `--due-date ""` is a usage error on create (nothing to clear) — omit the flag to leave it unset.
- `--ext-source`/`--ext-id` are optional (idempotency for app reports).

## Update (partial — only send what changes)

```
node scripts/questimus.js update <id> --state "In Progress"
node scripts/questimus.js update <id> --state Done --label-add verified   # append label, keeps existing set
node scripts/questimus.js update <id> --priority high
node scripts/questimus.js update <id> --start-date 2026-04-01 --due-date 2026-05-01   # set dates
node scripts/questimus.js update <id> --due-date ""                                    # clear a date
```
- **`--state` takes the state NAME** (`Backlog` / `Deferred` / `To Plan` / `To Execute` / `In Progress` / `Blocked` / `Done` / `Cancelled`), never a UUID. Quote multi-word names: `--state "To Plan"`, `--state "To Execute"`, `--state "In Progress"`. If you use the unquoted form, put the id BEFORE the flags — the parser consumes trailing words into the value, so `update --state In Progress <id>` would swallow the id.
- **Description flags REPLACE the whole description:** `--desc-md "…"` / `--desc-html "…"` / `--desc-file <path>` send a full new description — there is no append mode. Appending = get the current description + concat your addition + re-send the FULL text + re-read to verify.
- **`--parent <id>`** re-parents the item (identifier or UUID, target validated); `--parent ""` clears the parent.
- **Labels:** `--label` REPLACES the whole label set; `--label-add` appends one label to the existing set (deduped) — `update <id> --state Done --label-add verified` keeps current labels.
- **Dates:** `--start-date`/`--due-date` set the field; `""` clears it (sends null — the server persists null, verified). Updates that don't mention dates never touch them (no-clobber).
- **Ordering is enforced client-side on update:** the CLI reads current dates, resolves set+clear into the would-be state, and refuses resolved start > due **before** the PATCH (exit 2, `updated_at` unchanged). The server itself accepts start > due on PATCH (verified) — it only enforces the constraint at create. To swap dates past each other, do it in two updates.
- **Pin (exit 2) before any API call for:** invalid date values, bare date flags (`--start-date` with no value), `--flag=value` spellings, clear-at-creation, resolved start > due. Messages are pinned strings (see SKILL.md contract). A server 400 on a date-bearing request surfaces as `API rejected: <verbatim>`; a clear-only rejection as `server rejected clearing <field>: <verbatim>`. If a cleared field is still set after a 2xx, the CLI warns `WARNING: <field> still set after clear …` and exits 1.

## Comment (forbidden — description-only convention)

**Never post comments.** This skill's description-only convention forbids them: agents' comments can't be edited or deleted afterwards, so all record-keeping goes into the ticket description (see Update / `--desc-*` above).

Facts, should you ever need them:

- The endpoints exist and work: `POST`/`GET` on the **project-scoped** comments path (see Raw API below); the **workspace-level** comments GET 404s.
- The CLI refuses empty comment text (usage exit 2, before any API call).
- `comments <id>` reads a thread (total count + one row per comment, text as plain text).
- Comment **DELETION is unreliable** via the API — use the UI if a cleanup is ever needed.
- `<id>` must be the full identifier (`QUESTIMUS-123`) or the work-item UUID — bare sequences and short UUID prefixes 404 (applies to `update`, `delete`, `subs`, `comments` too).

## Delete (PERMANENT — only with explicit user confirmation)

```
node scripts/questimus.js delete <id> --yes
```
Deletion is permanent and only allowed for the item creator or an admin. Prefer `Cancelled` state over delete unless the item is truly wrong.

## Relations

```
POST /api/v1/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/work-items/{wid}/relations/
{ "relation_type": "blocked_by|blocking|duplicate|relates_to", "issues": ["<target-id>"] }
```

## Raw API (fallback)

```
GET    /api/v1/workspaces/main/work-items/QUESTIMUS-123/          # detail (state/type/labels = UUIDs)
PATCH  /api/v1/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/work-items/{wid}/   # partial update
POST   /api/v1/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/work-items/          # create
POST   /api/v1/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/work-items/{wid}/comments/   { "comment_html": "…" }   # project-scoped — works
GET    /api/v1/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/work-items/{wid}/comments/   # project-scoped — works (the workspace-level comments GET 404s)
GET    /api/v1/workspaces/main/work-items/search/?search=…         # → { issues: […] } (field is "issues")
GET    /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/issues/?filters={json}  # filtered list (JSON filters param!)
DELETE …/work-items/{wid}/                                        # permanent
```

- **Route scoping:** the workspace-scoped detail GET (`/api/v1/workspaces/main/work-items/<id>/`) takes **identifiers only** — a UUID there 403s; the project-scoped PATCH/POST take the **work-item UUID only**. (The CLI routes both correctly.)
- **`description_html` vs printed `description`:** `description_html` is the raw stored field; the CLI prints it as `description` (converted text). When PATCHing, always send `description_html`.
- **The main-API list exposes `parent_id`/`sequence_id` but NOT `identifier`** — keying list rows by identifier fails silently; resolve identifiers via the v1 detail GET.
- **History endpoints 500** — there is no reliable description history, so description updates are destructive: keep a backup of the current `description_html` before a full replace, and verify read-backs by visible content anchors (HTML comments are stripped server-side — they can't serve as markers).
- **Server down:** symptom `ERROR: fetch failed` — the Questimus stack is down. STOP and ask Karol (agents never start/restart the docker stack; `docker compose restart proxy` is his documented fix). A CLI `get` doubles as the health probe. **Sandbox caveat:** under Antigravity or sandboxed runners, network access (`BypassSandbox: true`) is required to reach the host port on `localhost:7000`; otherwise `fetch failed` triggers even if the service is healthy.
- **Duplicate reports:** don't merge content — record a pointer to the original ticket in THIS ticket's description, then move this one to **Cancelled**.
- **Unknown flags / `--help`:** an unknown flag is a usage error (exit 2, valid flags listed) — never a silent 404 lookup of the flag-as-id; a missing required id is also a usage error (exit 2), not a 404.
- **PowerShell stdout is a `string[]`:** capturing CLI stdout in PS yields an array — `-join` it before reusing it as `--desc-md`/`--write-md`, or only the first line passes.
- **Converter limits:** the CLI's md→HTML is a subset — pipe tables, headings, lists, blockquote, hr, links; no nested constructs. Use `--desc-file` for large content.

## Field semantics

- **v1 detail:** `state`, `type`, `labels`, `assignees`, `parent` are **UUIDs**; `description_html` is HTML.
- **main API list:** `type_id`, `state_detail.name`, `labels`/`assignees` are objects; `state_id`; `parent_id`.
- **Date fields:** `start_date` / `target_date` are date strings (null when unset) in both v1 detail and main-API list; the CLI prints empty string when unset. PATCH accepts null to clear (verified); update-path ordering is NOT enforced by the server (only the create serializer checks start <= target) — questimus guards updates client-side.
- **Filtering:** only the main API list filters, via the **JSON `filters` query param** (URL-encoded): `{"state_id__in":[…], "label_id__in":[…], "assignee_id__in":[…], "priority__in":[…], "issue_type__in":[…]}` with `and`/`or`/`not`. Flat params are ignored. `total_count` is the **unfiltered** project total — trust `results`. **A filtered list can silently drop rows — a missing row is not proof of nonexistence; verify via `get`.**
- **PowerShell-authored JSON bodies:** Windows PowerShell 5.1 writes UTF-8 **with BOM** (`Out-File`/`Set-Content`), which the API rejects with a misleading 400 — use pwsh 7 (BOM-less by default), `utf8NoBOM`, or author the body with node.
- **Pagination:** `per_page` default/max 1000; paginate via `next_cursor` only if a project exceeds 1000.
- **409 on create** happens only with `external_source`+`external_id` that already exist (idempotency) — reuse the returned id. Without external ids a 409 is unexpected — report it.
- **429:** the script retries 3× with backoff; if it still fails, report to the user.
