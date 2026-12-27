# Build Hooks

## Overview

Hooks are event-driven automation scripts that execute in response to the
harness's lifecycle events. Use hooks to validate operations, enforce policies,
add context, and integrate external tools into workflows.

**Key capabilities:**
- Validate tool calls before execution (PreToolUse)
- React to tool results (PostToolUse)
- Enforce completion standards (Stop, SubagentStop)
- Load project context (SessionStart)
- Automate workflows across the development lifecycle

The event-name set, the registration location, and the native config format
are per harness — the routing file read in Phase 0 carries them. Where the
exact shape is in doubt, mirror it from the harness's own installed examples or
ask the user — never silently guess.

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project root — that tells you which harness this project is configured for (or
ask the user which harness to configure). If several exist, or the target isn't
the harness you run in, prefer your own harness — you know which one you run in
— or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It carries the hook event names, the registration location, and the
native config format for the detected harness. Everything in this body applies
to every harness; only the routing file varies.

## Hook Types

### Prompt-Based Hooks (Recommended)

Use LLM-driven decision making for context-aware validation:

```json
{
  "type": "prompt",
  "prompt": "Evaluate if this tool use is appropriate",
  "timeout": 30
}
```

**Supported events:** Stop, SubagentStop, UserPromptSubmit, PreToolUse (the
exact set per harness is in the routing file)

**Benefits:**
- Context-aware decisions based on natural language reasoning
- Flexible evaluation logic without shell scripting
- Better edge case handling
- Easier to maintain and extend

### Command Hooks

Execute deterministic checks in the shell:

```json
{
  "type": "command",
  "command": "<shell> <plugin-root>/scripts/hook/validate.sh",
  "timeout": 60
}
```

**Use for:**
- Fast deterministic validations
- File system operations
- Calling external tools

The exact `"type"` keys, the payload passed to the hook script, and how the
script signals allow/deny are per harness — see the routing file.

## Hook Events

### Tool Execution Events

**PreToolUse** (before any tool executes)
- Use for: validating tool calls, checking permissions, blocking dangerous
  operations
- Blocks execution when the hook denies

**PostToolUse** (after a tool completes)
- Use for: logging results, triggering side effects, collecting telemetry
- Does not block execution

### Lifecycle Events

**SessionStart** (when a session begins)
- Load project context, set up environment, initialize resources

**SessionEnd** (when a session ends)
- Cleanup, log session data, save state

**UserPromptSubmit** (when the user submits a prompt)
- Validate prompt content, inject system instructions, collect context

### Completion Events

**Stop** (when the agent wants to finish)
- Validate completion, check that all work was done
- Prompt-based hooks only; can block exit if work remains

**SubagentStop** (when a subagent finishes)
- Intercept subagent completion, validate output, queue next steps

The exact event-name set and the per-event inputs (payload fields, input
variables) differ per harness — the routing file lists them for the detected
harness. Mirror-verify the current set from the harness's own installed
examples before relying on a specific event name; never guess.

## Hook Configuration

Hooks are registered in a per-harness config file, not created by dropping a
script in a folder. The registration file and its native format are per
harness — the routing file carries them:

- **claude-code:** the harness's settings file → `hooks` section; hook
  scripts live in the harness's hooks directory.
- **dsh:** the harness's hooks config file — **mirror-verify the exact shape**
  from the harness's own installed example (under its home dir) or ask the
  user; never guess.
- **antigravity/gemini/codex:** **no hooks in the shared convention** —
  **skip-and-note**; skip the artifact explicitly and tell the user hooks were
  skipped. Never silently omit.

## Testing Hooks

Use the shipped scripts to validate hook behavior (see `scripts/hook/README.md`
for the full workflow). Each script ships as `.ps1` (Windows) with a `.sh`
sibling (Unix) — pick by OS:

```powershell
# Test hook schema validity
./scripts/hook/validate-hook-schema.ps1 hooks/hooks.json

# Create sample input and test a hook script's execution
./scripts/hook/test-hook.ps1 --create-sample PreToolUse > test-input.json
./scripts/hook/test-hook.ps1 examples/hook/validate-bash.ps1 test-input.json

# Lint hook scripts for common issues (quoting, exit codes, hardcoded paths)
./scripts/hook/hook-linter.ps1 examples/hook/validate-bash.ps1 examples/hook/validate-write.ps1
```

## Advanced Patterns

See `references/hook/patterns.md` for:
- Context injection via SessionStart hooks
- Permission validation patterns
- Dangerous command blocking strategies
- Hook chain composition (multiple hooks per event)

See `references/hook/advanced.md` for:
- Custom hook authentication flows
- Database-backed hook decisions
- External service integration in hooks

## Examples

### Safety Hook (Block Destructive Commands)

```json
{
  "PreToolUse": [
    {
      "type": "prompt",
      "prompt": "Is this command dangerous? Block if it's 'rm -rf' or similar destructive operations."
    }
  ]
}
```

### Context Injection Hook (SessionStart)

```json
{
  "SessionStart": [
    {
      "type": "command",
      "command": "pwsh <plugin-root>/examples/hook/load-context.ps1"
    }
  ]
}
```

Full script: `examples/hook/load-context.ps1` (detects Node/Rust/Go/Python/Java
project type and exports it via the harness's hook environment file — exact
variable per the routing file).

### Validation Hook (PreToolUse)

```json
{
  "PreToolUse": [
    {
      "type": "command",
      "command": "pwsh <plugin-root>/examples/hook/validate-bash.ps1"
    }
  ]
}
```

Full script: `examples/hook/validate-bash.ps1` (blocks `rm -rf`, `dd`, `mkfs`;
asks for confirmation on `sudo`/`su`). See also `examples/hook/validate-write.ps1`
for the equivalent file-write validation (path traversal, system directories,
sensitive-file detection).

The snippets above show the shared shape; the matcher syntax, the command
strings, and the input variables are per harness — the routing file carries the
exact registration form and event/matcher vocabulary. Mirror-verify from the
harness's installed examples when unsure.

## Cross-References

Related skills:
- `references/plugin/overview.md` — Plugin structure and manifest configuration (in `build-primitive-authoring`)

Validation agents:
- `plugin-validator` — Validate hooks as part of plugin structure check

## See Also

- `references/hook/migration.md` — Migrating from basic command hooks to advanced
  prompt-based hooks
- `references/hook/patterns.md` — Common hook patterns and use cases (security
  validation, test enforcement, context loading, etc.)
- `references/hook/advanced.md` — Multi-stage validation, conditional execution,
  hook chaining, rate limiting, secret detection
- `references/harness/claude-code.md` — CC hook events, settings.json
  registration, and native config format
- `references/harness/shared.md` — dsh/antigravity/gemini/codex hook handling
- `examples/hook/load-context.ps1` — SessionStart hook: project-type detection
- `examples/hook/validate-bash.ps1` — PreToolUse hook: dangerous shell-command
  blocking
- `examples/hook/validate-write.ps1` — PreToolUse hook: unsafe file-write path
  blocking
- `scripts/hook/validate-hook-schema.ps1` — Validate a hooks config file's structure
- `scripts/hook/test-hook.ps1` — Run a hook script against sample or custom input
- `scripts/hook/hook-linter.ps1` — Lint hook scripts for common issues (quoting,
  exit codes, missing strict error handling)
- `scripts/hook/README.md` — End-to-end workflow tying the scripts together
