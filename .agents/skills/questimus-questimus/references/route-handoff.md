# Route: HANDOFF page (Questimus)

The Questimus HANDOFF lives in Questimus as a **page** (the repo file is no longer the working copy). ⚠️ Resolve the page **by name** via the CLI — never a memorized id: ids churn on renames.

## Whole-page replace

`handoff --write-md/--write-html/--write-file` REPLACE the whole page content — there is no append/trim mode. Appending or trimming means: read the current content, compose the FULL new content, write, then re-read to verify.

⚠️ Raw-PATCHing the page `description_html` directly can misplace inserted content (a server-side merge artifact was observed). Prefer the CLI `--write-md` path. `--write-file <path>` resolves relative paths against the process CWD — pass absolute paths.

## Read it

```
node scripts/questimus.js handoff
```

## Raw API (fallback)

```
GET /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/pages/   # list; find "HANDOFF" by name, use its <page-id>
GET /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/pages/<page-id>/
→ { name: "HANDOFF", description_html: "…" }
```

⚠️ The pages LIST returns an **empty `description_html`** for its rows — GET the page detail (`…/pages/<page-id>/`) for the actual content.

PowerShell note: `Invoke-RestMethod` mis-decodes these UTF-8 JSON responses — use node or the CLI for reads and writes.

## Update it (append/trim session records)

```
PATCH /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/pages/<page-id>/
{ "description_html": "<full new content>" }
```
The HANDOFF is a living document — when a session finishes work, update it (mark SP/T progress, next-task pointers) so the next session starts from it. This is a whole-page replace (see the warning at the top) — send the FULL new content, never just the inserted part.
