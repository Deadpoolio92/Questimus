# Route: plan structure (Questimus)

Plans are Plan-typed work items, optionally arranged as a **hierarchy**. The **root** is a Plan-typed item with no parent that is not Done; root selection requires exactly one such item. A **Cancelled root still counts as active** (only Done is excluded). With multiple active roots: plain `plan` lists them flat, `plan --full` walks EVERY active root's tree — so a stale Cancelled root can no longer hide the real tree.

This project tracks Questimus itself: currently a single flat migration plan (no SP/T hierarchy) plus feature/dev tickets. List plans with `list --type Plan`.

## Read it

```
node scripts/questimus.js plan            # the active root (Plan type, no parent, not Done) — multiple active roots print as a flat list
node scripts/questimus.js plan --full    # every active root's full tree (recursive)
node scripts/questimus.js list --type Plan   # all Plan-typed issues
```

⚠️ `plan --full` can rarely exit 1 with zero output on a server blip — retry once before investigating.

## Raw API (fallback)

```
GET /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/issues/?filters={"issue_type__in":["c163bb6f-cdcf-4ec9-b04e-5cbbfbea86b1"]}&per_page=1000
GET /api/workspaces/main/projects/ca67c7ab-6b87-454e-be68-e1a6cc9c2fe3/issues/{id}/sub-issues/   # children of any work item
GET /api/v1/workspaces/main/work-items/QUESTIMUS-7/                       # detail by identifier
```
