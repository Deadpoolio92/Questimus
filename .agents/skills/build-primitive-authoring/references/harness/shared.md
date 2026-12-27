# Shared Convention — DSH / Antigravity / Gemini / Codex — Runtime Mapping

Compact runtime mapping for the harnesses that share the `.agents/skills/` + `AGENTS.md` convention, used by the `build-primitive-authoring` skill at generation time. Read this file during Phase 0 when the detected (or chosen) harness is DSH, Antigravity, Gemini, or OpenAI Codex. Detailed authoring guidelines remain in `references/<domain>/overview.md`.

**Mirror/verify rule:** When generating native formats referenced below (such as DSH's `hooks.json` or MCP `cordis.yml`), mirror from the harness's live installed configuration or examples — never guess syntax from memory.

---

## 1. Where They Agree (The Shared Standard)

| Primitive | Project Location | Global Location | Notes |
|---|---|---|---|
| **Skill** | `.agents/skills/<name>/` | `~/.agents/skills/<name>/` | Standard folder package: `SKILL.md` + optional `scripts/`, `references/`, `assets/` |
| **Memory** | `AGENTS.md` (project root) | `~/.agents/AGENTS.md` | Canonical memory format shared across all four harnesses |

All core authoring guidance (predictability, progressive disclosure, information hierarchy, extraction over abstraction, 8-dimension rubric, tool scoping) applies universally. Only deployment paths and supported feature surfaces vary.

---

## 2. Per-Harness Specifics

### DSH (DeepSeek Harness)

| Primitive | DSH Location | Support Status | Notes |
|---|---|---|---|
| **Skills** | `.dsh/skills/` and `.agents/skills/` | Full native | Reads kebab-case keys: `name`, `description`, `whenToUse` (camelCase), `metadata`, `disable-model-invocation`, `user-invocable`. Silently ignores unknown keys. |
| **Agents** | `.dsh/agents/<name>/AGENT.md` | Full native | Canonical verbatim agent definition (`$DSH_HOME/agents/<name>/AGENT.md` globally). |
| **Commands** | `.dsh/commands/<name>/` | Plugin-registered | Mirror-verify syntax against installed plugin commands. |
| **Hooks** | `.dsh/hooks.json` | Native aggregate | PreToolUse event verified. Format: `{ "hooks": { "PreToolUse": [ { "matcher": "...", "hooks": [ { "type": "command", "command": "..." } ] } ] } }`. Script emits `permissionDecision` and `hookSpecificOutput`. |
| **MCP** | `.dsh/mcp/<name>/cordis.yml` | Native | Configured via `@deepseek-ai/dsh-mcp-client` plugin. Transport: `stdio`, command, args. |
| **Plugins** | DSH profile packages | Different artifact | NPM profile plugins in DSH profile, not user-scaffolded plugin directories. |
| **Memory** | `AGENTS.md` and `CLAUDE.md` | Full native | Native without pointer indirection. |

### Antigravity

| Primitive | Antigravity Location | Support Status | Notes |
|---|---|---|---|
| **Skills** | `.agents/skills/<name>/` | Full native | Legacy alias: `.agent/skills/`. Global: `~/.agents/skills/<name>/`. |
| **Agents** | `.agents/agents/<name>/AGENT.md` | Full native | Global: `~/.agents/agents/<name>/AGENT.md`. |
| **Memory** | `AGENTS.md` (project root) | Full native | Standard memory file. |
| **Commands** | — | Skip-and-note | Slash commands are not natively supported as standalone file artifacts. |
| **Hooks** | `.agents/hooks.json` | Limited / in-progress | Skip-and-note unless project specifies custom configuration. |
| **MCP** | `mcp_config.json` | Native / config | Configure in project root or `~/.gemini/config/mcp_config.json`. |
| **Plugins** | — | Skip-and-note | Deploy constituent skills, agents, and configs directly. |

### Gemini

| Primitive | Gemini Location | Support Status | Notes |
|---|---|---|---|
| **Skills** | `.gemini/skills/<name>/` | Full native | Alias: `.agents/skills/<name>/`. Global: `~/.gemini/skills/`. |
| **Memory** | `GEMINI.md` (or `AGENTS.md`) | Full native | `GEMINI.md` is default native name; `AGENTS.md` enabled via configuration. |
| **Commands / Hooks / Plugins** | — | Skip-and-note | Unsupported as standalone file structures; notify user explicitly. |

### OpenAI Codex

| Primitive | Codex Location | Support Status | Notes |
|---|---|---|---|
| **Skills** | `.agents/skills/<name>/` | Full native | Global: `~/.agents/skills/`. Package metadata in `agents/openai.yaml`. |
| **Memory** | `AGENTS.md` (project root) | Full native | Native root memory. |
| **Commands / Hooks / Plugins** | — | Skip-and-note | Unsupported as separate artifacts; deploy underlying scripts/logic directly. |

---

## 3. Skip-and-Note Rules

When authoring on non-Claude Code harnesses:
- **`skill-rules.json` auto-activation:** Claude-Code-specific. On other harnesses, the frontmatter `description` is the primary auto-activation mechanism.
- **Claude Code hook registration (`.claude/settings.json`):** DSH uses `.dsh/hooks.json` for PreToolUse; Antigravity, Gemini, and Codex do not have general lifecycle hook registration in scope. Explicitly note skipped hook bindings.
- **Claude Code plugin wrapper (`plugin.json`):** Packaging layer is Claude-Code-native. Deploy skills and agents directly into their target directories rather than packaging into a plugin folder.
- **Claude Code frontmatter extras:** Extra keys (`allowed-tools`, `model`, `effort`, `context: fork`, `hooks`) are either silently ignored or unsupported; skip or document as ignored.
