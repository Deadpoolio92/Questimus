---
name: gate-push
description: PreToolUse hook that intercepts any git push to main or master and defers to the user for explicit approval. All other pushes are allowed through automatically.
---

# gate-push

A PreToolUse hook that guards against accidental pushes directly to `main` or `master`. When Claude runs any Bash command matching `git push ... main` or `git push ... master`, the hook defers permission to the user — Claude cannot proceed until you approve or deny.

## What it does

- Matches any `Bash` tool call
- If the command matches `git push.*(origin )?(main|master)` → returns `permissionDecision: "defer"` with a human-readable reason
- All other Bash commands → returns `permissionDecision: "allow"` immediately

## Deploy

The install script:

1. Merges `hook.json` into `.claude/settings.json` under `hooks.PreToolUse`
2. Copies `gate_push.ps1` to `.claude/hooks/gate_push.ps1` in the target project

The `.claude/hooks/` directory must exist in the target project.

## Dependencies

None. Pure PowerShell, reads stdin JSON via `$input`.
