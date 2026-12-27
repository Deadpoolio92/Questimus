# Claude Code Harness — Runtime Mapping for Primitive Authoring

Compact runtime mapping for Claude Code, used by the `build-primitive-authoring` skill at authoring/generation time. Read this file during Phase 0 when Claude Code is the target harness. Detailed craft principles and validation remain in `references/<domain>/overview.md`; this file provides runtime locations, configuration syntax, and native schemas.

**Mirror/verify rule:** Exact frontmatter keys and config schemas may evolve across Claude Code versions. If unsure, verify against the harness's live docs (https://code.claude.com/docs) or installed examples — never silently guess.

---

## 1. Locations Table

| Primitive | Project Location | Global Location | Notes |
|---|---|---|---|
| **Skill** | `.claude/skills/<name>/` | `~/.claude/skills/<name>/` | Package with `SKILL.md` + optional `scripts/`, `references/`, `assets/` |
| **Agent** | `.claude/agents/<name>/AGENT.md` | `~/.claude/agents/<name>/AGENT.md` | Single file or folder-bundled (`deploy_shape: bundled`) |
| **Command** | `.claude/commands/<name>.md` | `~/.claude/commands/<name>.md` | Slash command file (`/name [args]`) |
| **Hook** | `.claude/settings.json` → `hooks` | `~/.claude/settings.json` → `hooks` | Scripts typically stored in `.claude/hooks/` |
| **MCP Server** | `.mcp.json` (root) | `~/.claude.json` → `mcpServers` | Project-scoped vs user-global MCP servers |
| **Plugin** | `.claude-plugin/plugin.json` | Installed via marketplace / config | Bundles commands, agents, skills, hooks into one package |
| **Memory** | `CLAUDE.md` (root) | `~/.claude/CLAUDE.md` | Thin `@AGENTS.md` pointer importing canonical memory |

---

## 2. Skills

### Package Layout
```
.claude/skills/<name>/
├── SKILL.md          (required: YAML frontmatter + markdown body)
├── scripts/          (executable helpers — invoked, not read into context)
├── references/       (reference docs — loaded into context on demand)
└── assets/           (output artifacts / boilerplate templates — not instructions)
```

### Frontmatter Schema (SKILL.md)
| Key | Standard | Purpose |
|---|---|---|
| `name` | Open Agent Skills | Lowercase kebab-case identifier matching directory name |
| `description` | Open Agent Skills | Trigger phrasing — primary activation signal seen by agent pre-invocation |
| `license` | Open Agent Skills | License identifier (e.g. MIT, Apache-2.0) |
| `compatibility` | Open Agent Skills | Target harness platforms (e.g. `claude-code`) |
| `metadata` | Open Agent Skills | Arbitrary key-value metadata object |
| `allowed-tools` | Claude Code | Pre-approved tool names or scoped calls (avoids user permission prompts) |
| `disallowed-tools` | Claude Code | Explicitly blocked tool list for the duration of skill execution |
| `disable-model-invocation` | Claude Code | `true` restricts invocation to user only (`/skill-name`); hides from autonomous triggering |
| `user-invocable` | Claude Code | `false` restricts invocation to autonomous agent / other skills only |
| `argument-hint` | Claude Code | Text hint shown in UI autocomplete when user types `/skill-name` |
| `model` | Claude Code | Model override while the skill runs |
| `effort` | Claude Code | Reasoning-effort override (`low`, `medium`, `high`) |
| `context` | Claude Code | `fork` executes skill in an isolated subagent context |
| `agent` | Claude Code | Subagent type paired with `context: fork` |
| `background` | Claude Code | Run asynchronously in background |
| `hooks` | Claude Code | Scoped hook definitions active only while skill runs |
| `paths` | Claude Code | Glob patterns auto-loading the skill when matching files are edited |

*Deadlock trap:* Never combine `disable-model-invocation: true` and `user-invocable: false` (creates an unreachable skill).

### Invocation Control Matrix

How `disable-model-invocation` and `user-invocable` interact:

| Frontmatter | User can invoke? | Claude can invoke? | When loaded into context |
|---|---|---|---|
| (default — both omitted) | Yes | Yes | Description always in context. Full skill loads when invoked. |
| `disable-model-invocation: true` | Yes | No | Description NOT in context. Full skill loads when user invokes. |
| `user-invocable: false` | No | Yes | Description always in context. Full skill loads when Claude invokes. |

Key nuances:
- `user-invocable: false` only controls `/` menu visibility, NOT the Skill tool. To block programmatic invocation, use `disable-model-invocation: true`.
- `disable-model-invocation: true` is the strongest restriction. It removes the skill from Claude's context entirely AND prevents Skill tool access.
- When both fields are at defaults, Claude sees the description at all times but only loads the full skill content when it decides to invoke it.
- *Deadlock trap:* Combining `disable-model-invocation: true` and `user-invocable: false` creates an unreachable skill.

### String Substitutions

Available placeholders in skill content:

| Variable | Description | Example |
|---|---|---|
| `$ARGUMENTS` | All arguments passed when invoking the skill | `/fix-issue 123` → `$ARGUMENTS` = `123` |
| `$ARGUMENTS[N]` | Specific argument by 0-based index | `$ARGUMENTS[0]` = first arg |
| `$N` | Shorthand for `$ARGUMENTS[N]` | `$0` = first arg, `$1` = second |
| `${CLAUDE_SESSION_ID}` | Current session ID | Session-specific tracking and log isolation |

**Automatic fallback:** If `$ARGUMENTS` is omitted (not present anywhere in the skill content), arguments passed at invocation are automatically appended as `ARGUMENTS: <value>` at the end of the skill prompt.

### Subagent Execution (`context: fork`)

Add `context: fork` to run a skill in an isolated subagent context. The skill content becomes the subagent's task prompt. The subagent does NOT have access to prior conversation history, keeping main context clean.

- **`agent` pairing options:**
  - `Explore` — Haiku model, read-only tools. Best for code search, file discovery, and research legwork.
  - `Plan` — Inherits model, read-only tools. Best for planning research and read-only analysis.
  - `general-purpose` (default when omitted) — Inherits model, all tools. Best for complex multi-step execution.
  - Custom agent — Any agent defined under `.claude/agents/<name>/AGENT.md`.
- **Directionality:**
  - Skill running inside an agent: `context: fork` + `agent: <type>` (system prompt from agent type, task from `SKILL.md`).
  - Agent preloading skills: `skills: [name1, name2]` in agent frontmatter (system prompt from agent body, skills provide reference or task tools).
- **When to use:** Self-contained tasks producing verbose output, or tasks requiring strict tool/model restrictions. Avoid for skills that require conversational back-and-forth or rely on current session context.

### Dynamic Context Injection (`!`command``)

The `!`command`` syntax executes shell commands *before* the skill prompt is passed to the model. The output of the command replaces the placeholder inline:
- Executes at prompt preprocessing time (the model only sees the final rendered output).
- Ideal for injecting git status (`!`git status --short``), branch diffs, live file listings, or environment variables.

### Description Budget & Permissions

- **Character budget:** Skill descriptions are loaded into context upfront for routing decisions. The budget is 2% of the context window (fallback 16,000 characters across all active skills). Override via `SLASH_COMMAND_TOOL_CHAR_BUDGET`.
- **Permissions syntax:** Specific skills can be allowed or denied via `/permissions` or settings rules: `Skill(name)` for exact match, `Skill(name *)` for prefix match with arguments.
- **Extended thinking:** Including `ultrathink` anywhere in skill content triggers extended thinking mode.

### Auto-Activation: `skill-rules.json` (CC-Only)
Location: `.claude/skills/skill-rules.json`. Defines keyword, intent, file-path, and content triggers.
- Guardrails: `type: "guardrail"`, `enforcement: "block"`, `priority: "critical"`, with `blockMessage` containing `{file_path}`.
- Domain skills: `type: "domain"`, `enforcement: "suggest"`, advisory reminders injected into context.

---

## 3. Agents

### Frontmatter Schema (AGENT.md)
| Key | Type | Description |
|---|---|---|
| `name` | string | Kebab-case identifier matching the folder or file name |
| `description` | string | Trigger criteria AND instruction for what the delegating context must provide |
| `tools` | list | Whitelist of tools granted to the agent; minimum-viable tier |
| `disallowedTools` | list | Explicitly forbidden tools |
| `model` | string | Model override (`claude-3-7-sonnet`, `claude-3-5-haiku`, etc.) |
| `color` | string | Category color: `blue` (builder), `orange` (reviewer), `purple` (vault-ops), `yellow` (explore), `green` (setup), `cyan` (writer) |
| `effort` | string | Reasoning effort (`low`, `medium`, `high`) |
| `permissionMode` | string | Execution permission level |
| `skills` | list | Skills preloaded into agent context |
| `hooks` | list | Hook event bindings scoped to agent |
| `maxTurns` | integer | Execution turn limit |
| `memory` | boolean | Retain memory across turns |
| `background` | boolean | Run as background agent |
| `isolation` | string | Environment isolation level |

### Bundled Agents Pattern
For agents requiring local references, scripts, or project tailoring:
- Subfolders (`references/`, `scripts/`, `assets/`) mirror 1:1 next to deployed `AGENT.md`.
- Project-local tailoring: `<name>.local.md` placed alongside `AGENT.md` (never committed to library; preserved across deploys).
- Prompt contract: Agent prompt must explicitly check for sibling `<name>.local.md` and reference subfolders at runtime.

---

## 4. Commands

### File Structure (.claude/commands/<name>.md)
```markdown
---
description: Brief description shown in slash command autocomplete
argument-hint: "[optional-arg-hint]"
allowed-tools: [read, grep, bash]
model: claude-3-7-sonnet
---

Instructions and prompt template for execution.
Use $ARGUMENTS for all passed arguments, or $1, $2 for positional arguments.
```

### Argument Substitution
- `$ARGUMENTS`: Entire argument string passed after the command name.
- `$1`, `$2`, `$3`: Positional arguments parsed from whitespace-delimited tokens.
- `ask_user_question`: Use for interactive prompts when required arguments are missing.

---

## 5. Hooks

### Registration (.claude/settings.json)
```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "write_file|edit_file",
        "type": "command",
        "command": "pwsh -File .claude/hooks/validate-write.ps1"
      }
    ],
    "Stop": [
      {
        "matcher": ".*",
        "type": "command",
        "command": "pwsh -File .claude/hooks/evidence-gate.ps1"
      }
    ]
  }
}
```

### Lifecycle Events & Exit Codes
- **PreToolUse**: Executes before tool call. Exit code `0` allows; exit code `2` blocks execution and returns stderr to agent.
- **PostToolUse**: Executes after tool call completes. Non-blocking logging and validation.
- **Stop**: Executes when session ends. Enforces quality gates and deliverables.
- **UserPromptSubmit**: Fires before prompt is processed; stdout injected as context suggestion.

---

## 6. MCP Servers

### Configuration (.mcp.json)
```json
{
  "mcpServers": {
    "my-service": {
      "command": "node",
      "args": ["dist/index.js"],
      "env": {
        "API_KEY": "${MY_SERVICE_API_KEY}"
      }
    },
    "remote-service": {
      "url": "https://api.example.com/mcp",
      "headers": {
        "Authorization": "Bearer ${REMOTE_TOKEN}"
      }
    }
  }
}
```

### Guidelines
- Transport types: `stdio` (local subprocess), `sse` / `http` (remote servers).
- Secrets: Never hardcode secrets in `.mcp.json`; interpolate environment variables via `${ENV_VAR}`.

---

## 7. Plugins

### Manifest (.claude-plugin/plugin.json)
```json
{
  "name": "my-plugin",
  "version": "1.0.0",
  "description": "Comprehensive plugin bundle",
  "author": { "name": "Author" },
  "keywords": ["productivity", "tools"],
  "commands": "commands/",
  "agents": "agents/",
  "skills": "skills/",
  "hooks": "hooks.json",
  "mcpServers": ".mcp.json"
}
```

### Conventions
- Sub-components in `commands/`, `agents/`, `skills/` are auto-discovered.
- Root path references in hook scripts use `${CLAUDE_PLUGIN_ROOT}`.
- Per-project settings use `.claude/<plugin-name>.local.md`.
