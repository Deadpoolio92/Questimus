---
name: questimus-questimus
description: "Work on Questimus tickets and plans in Questimus: read the HANDOFF page (if present), list/create/resolve work-items and update their descriptions in the Questimus project via the Questimus REST API (scoped to project ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3 in workspace main)."
harness: universal
allowed-tools:
  - Read
  - Write
  - Edit
  - Grep
  - Glob
  - Bash
triggers:
  - questimus
  - work on next ticket
  - work on tickets
  - triage reports
  - resolve issues
  - read the handoff
  - what is in the plan
  - save progress
  - save state
  - context save
  - where was I
  - pick up where I left off
  - restore context
---

# Questimus — Questimus project skill

This skill is the interface to the **Questimus** project in Questimus. It is deployed per-project: only this skill is present in the Questimus context, so generic triggers apply. The project name appears in the description only (for disambiguation in sessions that carry multiple questimus skills).

## How to use this skill

- **Read the routes on demand** — this file is the orchestrator; the exact recipes live in `references/`:
  - `references/route-meta.md` — states/labels/types UUIDs (hardcoded) + re-resolve fallback
  - `references/route-handoff.md` — the HANDOFF page (read + update)
  - `references/route-plan.md` — the plan structure
  - `references/route-ticket.md` — tickets: list/read/create/update/search/delete, the description-only convention (safe description editing) + field semantics
- **Prefer the CLI** — `scripts/questimus.js` wraps the API (auth, UUID resolution, clean output). Raw API calls are documented in the routes as fallback. Recipes below run `node scripts/questimus.js` from the skill base dir; with a project-scoped deployment the full path is `.agents/skills/questimus-questimus/scripts/questimus.js` (or `.claude/skills/…`/`.dsh/skills/…` per harness).

## Scope

- **Workspace:** `main` · **Project:** `Questimus` (id `ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3`)
- **Base URL:** `http://localhost:7000`
- **Token:** read from `.token` in this skill folder (gitignored; deployed by `Arsenal/scripts/deploy-tokens.ps1`). Never print, never commit, never paste into chat.
- **Auth:** `X-Api-Key` header. The `.token` file already holds the full value (including the `plane_api_` prefix) and the CLI sends it verbatim — never prefix it again. Rate limit 60/min per token (local install raised to 1000/min).
- **Token scope:** read/write ONLY the Questimus project. 401/403 = wrong token or missing membership — stop and report.

## Conventions

- **States (8):** `Backlog` · `Deferred` · `To Plan` · `To Execute` · `In Progress` · `Blocked` · `Done` · `Cancelled` — UUIDs in route-meta (`Backlog` = untriaged; `Deferred` = triaged, waiting on an outstanding plan/release/condition; `To Plan` = promoted from backlog, needs planning; `To Execute` = planned/scoped, ready for execution).
- **Types (3):** `Plan` (hierarchy) · `Ticket` (default) · `Design` (design/UI-UX work items) — UUIDs in route-meta.
- **Labels:** `idea`, `user-report`, `verified` — UUIDs in route-meta.
- **Priorities:** `urgent | high | medium | low`.
- **Identifiers:** zero-padded keys (`QUESTIMUS-001`) in the UI. Commands take the full identifier (`QUESTIMUS-7`) or the work-item UUID — **bare sequences (`7`) and short UUID prefixes 404**. `search` resolves fragments (it returns UUIDs; `get` a result for details).
- **Descriptions are HTML** — the CLI converts markdown for you (`--desc-md` or `--desc-file`); raw API calls must send `description_html`.
- **Dates:** `--start-date`/`--due-date` on `create` and `update` take real calendar dates (YYYY-MM-DD). On `update`, `""` clears a date (sends null — the server persists it); on `create`, clearing is a usage error (omit the flag). The CLI validates dates and start <= due client-side, exit 2, before any API call. Updates that don't mention dates never touch them. Full message contract below.
- **PS stdout is a `string[]`:** capturing CLI stdout in PowerShell yields a `string[]` — `-join` it before reusing as `--desc-md`/`--write-md`, or only the first line passes.
- **Service down:** `ERROR: fetch failed` on localhost:7000 = the Questimus stack is down — STOP and ask Karol (agents never start/restart the Questimus docker stack; `docker compose restart proxy` is his documented fix). A CLI `get` doubles as the health probe. **Sandbox caveat:** under Antigravity or sandboxed runners where network access is disabled by default (`BypassSandbox: false`), commands connecting to localhost fail with `ERROR: fetch failed` even when the Docker stack is healthy. Always verify network permissions (`BypassSandbox: true`) before diagnosing the stack as down.

## Workflows

### Start a session
1. Read the **HANDOFF page** (`node scripts/questimus.js handoff`) — the single working record of open work. If absent, it prints `Page "HANDOFF" not found` and exits 1.
2. Read the plan structure (`node scripts/questimus.js plan --full`) to see what's next — plain `plan` prints only the root line; the tree needs `--full`.

### End a session
1. Write your run-state summary to the **HANDOFF page**: `node scripts/questimus.js handoff --write-file run-state.md` (or `--write-md "…"` / `--write-html "…"`). Creates the page if missing, updates it if present.
2. `--write-md`/`--write-html`/`--write-file` REPLACE the whole page — appending/trimming means read the current content, compose the FULL new content, write, then re-read to verify.

### Session continuity / context checkpoints (save & restore)

Questimus replaces ad-hoc local file checkpoints (`context-save` / `context-restore`) with a two-level session continuity model:
- **General session pause / broad working memory**: Handled via the project HANDOFF page (`node scripts/questimus.js handoff --write-md "..."` to save state; `node scripts/questimus.js handoff` to restore context / pick up where you left off).
- **Mid-ticket split / task pause**: Handled by recording in-flight progress directly in the active ticket description (`node scripts/questimus.js update <id> --desc-md "..."`). Append current progress, blockers, or next steps to the description so any session can resume work on the ticket seamlessly.

### Triage a user report
1. List `user-report`-labeled issues: `node scripts/questimus.js list --label user-report`.
2. Reproduce/assess; dedupe via `search`; set priority; move to **To Plan** (triage does NOT start work).
3. Record the triage result in the ticket DESCRIPTION (description-only convention — never post comments; safe editing path: route-ticket.md).

### Work on a ticket
1. Read the ticket (`get`) and its context (related tickets via `search`).
2. Move to **In Progress** (`update <id> --state "In Progress"`), do the work, record progress by appending to the ticket description.
3. Verify against the ticket's DoD; move to **Done** and add label `verified` (use `--label-add` to keep existing labels; `--label` replaces the whole set).

### Resolve a user report
1. Confirm the fix; record the resolution in the ticket description; move to **Done**.
2. Not reproducible: record findings in the description and move to **Blocked** or **Cancelled**.

### Create a ticket (new work / ideas)
1. `search` first (dedupe).
2. `create --name … --desc-md … --state Backlog --priority … --type Ticket [--label …] [--start-date YYYY-MM-DD --due-date YYYY-MM-DD]` — on pwsh 7.6.6, `--desc-md` handles quotes/special characters fine (byte-exact round-trip, ARSENAL-132); `--desc-file <path>` remains only for very large content. A create without any description is rejected by the server, so always pass one. When the due date is SLA-relevant, set it at creation — a later `update --due-date …` works too.

## Error-message contract (date flags)

Messages go to stderr. Exit codes: validation/usage = 2, warning = 1. Order-independent; verbatim strings:

| Case | Message |
|---|---|
| invalid date value | `--<flag> expects a date in YYYY-MM-DD format - got "<value>"` |
| bare date flag (no value) | `--<flag> requires a date value - try --<flag> 2026-09-20 or --<flag> "" on update to clear` |
| `--flag=value` spelling | `--<flag>=... is not supported - use the space form: --<flag> 2026-09-20` |
| clear at creation | `--<flag> "" cannot clear at creation - omit the flag to leave it unset` |
| resolved start after due (create or update) | `start_date (<start>) cannot be after target_date (<target>)` |
| server 400 on a date-bearing request | `API rejected: <verbatim first error line>` |
| clear-only 400 (sole date key is the cleared one) | `server rejected clearing <field>: <verbatim message>` |
| clear not persisted after a 2xx | `WARNING: <field> still set after clear - server did not persist it` |

Server facts (battery-verified 2026-09-17): the create serializer enforces start <= target; the **update** path accepts any dates (no ordering check) — the CLI is the guard; PATCH with null clears a date (200). Any date-bearing CLI error exits 2 before its API call, so an unchanged `updated_at` proves no mutation happened.
## Rules

- **Description-only.** Never post comments (agents' comments can't be edited or deleted afterwards) — all record-keeping goes into the ticket description. Descriptions replace whole: append = get the current description + concat + re-send the full text + verify (safe editing path in route-ticket.md).
- **Verify after every write** (`update`/`handoff`): re-read and verify — a success line is not proof of persist.
- Never print or commit the token; never paste it into chat.
- Prefer the CLI; keep payloads minimal.
- 401/403 → token wrong or lacks membership — stop and report, no workarounds.
- 409 on create with external ids → already exists — reuse; without external ids → unexpected, report.
- 429 → the CLI retries 3× with backoff; if it still fails, report to the user.
- Delete is permanent — only with explicit user confirmation; prefer `Cancelled`.
- The v1 list endpoint ignores filters — use the CLI `list` (JSON filters) for any filtered listing.
- Filtered `list` output can silently omit existing rows (observed once) — before concluding a ticket doesn't exist, verify with `get <identifier>`.

## Post-run review

After finishing a work session with this skill (any real work done — triage, ticket work, plan/HANDOFF updates), run the **post-run-review** skill against this run: it checks the run against this skill's spec (stale UUIDs, changed endpoints, broken recipes) and returns a recommendation-only verdict. Report the verdict to the user. This keeps the skill from silently rotting as Questimus changes.
