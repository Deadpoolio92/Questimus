# Tech Debt Ledger Tracking Guide

A documented shortcut with a named ceiling and an upgrade path/trigger is acceptable; an undocumented shortcut (or one without an upgrade trigger, which silently rots) is not. Every deliberate ponytail shortcut is marked with a `ponytail: <ceiling>, <upgrade path>` comment. This harvests them into one ledger so a deferral cannot quietly rot into permanent tech debt.

## Scan Procedure

Grep the repository for comment markers, skipping `node_modules`, `.git`, and build output directories:

```bash
grep -rnE '(#|//) ?ponytail:' .
```
*(Add other language-specific comment prefixes if the target codebase uses them).*

Each hit becomes one ledger row. The comment prefix ensures that prose merely mentioning the convention is kept out of the ledger.

## Output Format

One row per marker, grouped by file:

`<file>:<line>, <what was simplified>. ceiling: <the limit named>. upgrade: <the trigger to revisit>.`

The standard convention is `ponytail: <ceiling>, <upgrade path>`, so extract the ceiling and trigger directly from the comment.
If an owner per row is needed, run:
```bash
git blame -L<line>,<line> <file>
```

### Rot Risk Tagging

Flag the rot risk: any `ponytail:` comment that names no upgrade path or trigger gets a `no-trigger` tag. Those are the shortcuts that silently rot.

End with: `<N> markers, <M> with no trigger.`
If nothing is found: `No ponytail: debt. Clean ledger.`

## Boundaries & Persistence

- **Read-only**: Reads and reports only; makes no edits automatically.
- **Persistence**: Upon request, writes the formatted ledger to a file (e.g. `PONYTAIL-DEBT.md`).
- **One-shot**: "stop ponytail-debt" or "normal mode" to revert.
