---
name: post-write-lint
description: PostToolUse hook that runs the project linter after every file write — prevents lint debt accumulating across a session
---

# post-write-lint

A `PostToolUse` hook on `Write` that auto-detects and runs the project linter
after every file write. Advisory (exit 1, not 2) — it warns but does not block.

## Supported linters (auto-detected)

| Language      | Linter (tried in order) |
| ------------- | ----------------------- |
| TS/JS/JSX/TSX | ESLint → Biome          |
| Python        | Ruff → Flake8           |
| Ruby          | RuboCop                 |
| Go            | golangci-lint           |
| Rust          | cargo clippy            |
| Shell         | ShellCheck              |

If no linter is found for the file type, the hook exits cleanly.

## Deploy

1. Copy `post-write-lint.sh` to `.claude/hooks/post-write-lint.sh`
2. Make executable: `chmod +x .claude/hooks/post-write-lint.sh`
3. Merge hook.json into `.claude/settings.json` under `hooks`

**Only add this hook if the project has a linter.** On projects without one,
this hook is noise.

## hook.json entry

```json
{
  "PostToolUse": [
    {
      "matcher": "Write",
      "hooks": [
        {
          "type": "command",
          "command": "bash .claude/hooks/post-write-lint.sh"
        }
      ]
    }
  ]
}
```

## Exit behavior

- Exit `0` — lint clean (or no linter found)
- Exit `1` — lint issues found; output goes to stderr as an advisory warning

Exit `1` from a `PostToolUse` hook is advisory only — it does not block the agent.
The agent sees the warning in its tool output and can choose to fix issues.
