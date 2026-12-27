---
name: security-gate
description: PreToolUse hook that hard-blocks destructive shell commands — rm -rf, Remove-Item -Recurse -Force, force push, git reset --hard, DROP TABLE/DATABASE, TRUNCATE, chmod -R 777, etc.
---

# security-gate

A `PreToolUse` hook on `bash|pwsh` (rendered as `Bash` in Claude Code, `bash|pwsh` in DSH, and `run_command` in Antigravity) that hard-blocks destructive shell commands before they execute.

## Blocked patterns (1:1 parity across `.ps1` and `.sh`)

- `rm -rf`, `rm -fr`, `rm -v -r -f`, `rm <path> -r -f`, `rm --recursive --force` — recursive force delete (including intervening flags/arguments)
- `Remove-Item -Recurse -Force` (and PowerShell aliases `ri`, `rm`, `del`, `erase`, `rd`, `rmdir` with `-r`/`-Recurse` and `-fo`/`-Force` in any order) — PowerShell recursive force delete
- `git push --force` (excluding `--force-with-lease`), `git push -f` (including trailing `-f` after remote/branch) — force push
- `git reset --hard` — hard reset (loses uncommitted work)
- `git clean -f`, `git clean -fd` — force-remove untracked files/directories
- `git branch -D` — force-delete a branch (bypasses the unmerged-changes check)
- `git checkout .`, `git restore .` — discard all uncommitted working-tree changes
- `DROP TABLE`, `DROP DATABASE`, SQL `TRUNCATE [TABLE] <name>`, CLI `truncate` — destructive SQL / truncation (scoped to avoid false positives in prose/commit messages)
- `DELETE FROM ... WHERE 1=1` — wipe table
- `mkfs` — format filesystem
- `dd if=` — disk write
- `chmod -R 777` — world-writable recursive
- `sudo rm` — root delete
- `:(){:|:&};:` — fork bomb

## Multi-harness protocol

- **Claude Code / DSH** (`tool_input.command`): on match, writes a diagnostic to `stderr`, emits JSON with `permissionDecision: "deny"` and `hookSpecificOutput.permissionDecision: "deny"`, and exits with code `2` (hard block). On allow, exits `0`.
- **Antigravity** (`toolCall.args.CommandLine`): on match, writes a diagnostic to `stderr`, emits JSON with `decision: "deny"`, and exits `0`. On allow, emits `{"decision":"allow"}` and exits `0`.
- **Fail-closed**: non-empty malformed JSON payloads (or missing `python3`/`python` in `security-gate.sh`) write an error to `stderr`, emit deny JSON, and exit `2`. Multiline commands are flattened before regex matching.

## Canonical `hook.json`

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "bash|pwsh",
        "run": "security-gate.ps1",
        "interpreter": "pwsh-noprofile"
      }
    ]
  }
}
```

## Notes

- `security-gate.ps1` uses built-in `ConvertFrom-Json` and .NET regex (no external runtime required).
- `security-gate.sh` provides 1:1 parity for POSIX/non-Windows environments (requires `python3` or `python` for JSON parsing and regex matching).
- If a blocked command is intentional, run it manually in your terminal.
- The hook is deterministic — it cannot be overridden by the agent.
