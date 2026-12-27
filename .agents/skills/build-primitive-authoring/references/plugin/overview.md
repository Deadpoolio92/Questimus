# Build Plugins

## Overview

Plugins are a packaged, auto-discovered bundle of harness components —
commands, agents, skills, hooks, and MCP server configs — with a manifest that
describes the package. This skill teaches plugin architecture, component
types, manifest configuration, and the scaffolding workflow.

**Key concepts:**
- Conventional directory layout for auto-discovery
- Manifest-driven configuration (`.claude-plugin/plugin.json` on claude-code)
- Component-based organization (commands, agents, skills, hooks, MCP)
- Portable path references (`${CLAUDE_PLUGIN_ROOT}` on claude-code)
- Per-project settings (`.claude/plugin-name.local.md` on claude-code)

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project — that tells you which harness this project is configured for (or ask
the user which harness to configure). If several exist, or the target isn't
the harness you run in, prefer your own harness — you know which one you run in
— or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It carries the plugin layout, manifest format, and settings pattern
for the detected harness. Everything in this body applies to every harness
(component development, scaffolding workflow, validation); only the routing
file varies.

> The plugin packaging layer is **claude-code-native**. On the
> shared-convention harnesses (dsh/antigravity/gemini/codex) the routing file
> says so and this skill **skip-and-notes** the packaging artifact — tell the
> user plugins were skipped; the component-level guidance below still applies
> because commands, agents, skills, and hooks deploy directly on those
> harnesses (see `references/harness/`). Never silently omit.

## Directory Structure

Plugins follow a standardized directory structure with automatic component
discovery — the exact tree and file names are per harness (claude-code:
`references/harness/claude-code.md`). All component folders (`commands/`,
`agents/`, `skills/`, `hooks/`) are optional; only the manifest is required.

## Plugin Manifest

The manifest is the single source of truth for plugin metadata and
auto-discovery settings. The exact file, required fields, and `entry_points`
schema are per harness — claude-code uses `.claude-plugin/plugin.json` (full
schema in the routing file).

### Auto-Discovery

Commands, agents, and skills are auto-discovered from their convention
folders; hooks and MCP configs are explicitly referenced. The exact discovery
rules for the detected harness are in the routing file.

## Plugin Settings Pattern

Plugins can expose per-project configuration that users customize without
editing the plugin itself. The mechanism — a user-managed settings file the
plugin reads at runtime (YAML frontmatter for structured config, a markdown
body for documentation, gitignored) — is claude-code-specific in its file
location and shape: see the routing file. The skill ships supporting material
for the settings read/write/validate flow:

- `examples/plugin/read-settings-hook.ps1` — complete hook that quick-exits when the
  settings file is missing, parses the frontmatter, and refuses to treat any
  file whose path contains `.env` or `secret` as a settings file.
- `examples/plugin/create-settings-command.md` — the matching write side (a command
  that creates/updates the settings file from user answers).
- `examples/plugin/example-settings.md` — fill-in-the-blanks settings templates.
- `scripts/plugin/parse-frontmatter.ps1` / `scripts/plugin/validate-settings.ps1` — extract
  a field from the settings file's frontmatter; validate its structure
  before relying on it.
- `references/plugin/parsing-techniques.md` — detailed field-extraction and
  body-parsing patterns.
- `references/plugin/real-world-examples.md` — settings state patterns seen in real
  plugins (multi-agent swarm coordination, Ralph-style loops).

## Component Development

Each component type (command, agent, skill, hook) has specialized development
guidance:

- **commands**: guided workflows, slash-invoked by users. See `build-command`.
- **agents**: autonomous subprocesses for complex multi-step work. See `build-agent`.
- **skills**: modular knowledge packages the harness uses contextually. See `build-skill`.
- **hooks**: event-driven automation on the harness's lifecycle events. See `build-hook`.

## Worked Examples by Complexity

Three complete, ready-to-adapt plugin layouts at increasing complexity —
read the one closest to the target plugin before scaffolding from scratch
(claude-code-flavored layouts; adapt per the routing file):

- `examples/plugin/minimal-plugin.md` — single command, no dependencies
- `examples/plugin/standard-plugin.md` — commands + agents + skills, typical size
- `examples/plugin/advanced-plugin.md` — full component mix including hooks and
  MCP servers, production-shaped manifest and metadata

## Plugin Scaffolding Workflow

When the user asks to create a new plugin, follow this flow:

### Phase 1: Discovery

1. Understand plugin purpose, problem it solves, target users
2. Identify plugin type (integration, workflow, analysis, toolkit, reference)
3. List required components (commands, agents, skills, hooks, MCP servers)

### Phase 2: Design

1. Sketch component interactions and data flow
2. Plan per-component triggering (when/how each activates)
3. Design settings structure (if user-configurable behavior needed)
4. Clarify validation rules and error handling

### Phase 3: Implementation

1. Create the plugin directory and manifest per the routing file
2. Implement components using the `build-command`, `build-agent`,
   `build-skill`, `build-hook` skills
3. Run the review/validation agents for quality assurance
4. Add `scripts/plugin/` and `references/plugin/` as needed for each component

### Phase 4: Validation

1. Run the plugin validation agent on the completed plugin
2. Verify all components are discoverable per the manifest
3. Test triggering conditions for each component
4. Check naming conventions and file organization

### Phase 5: Documentation

1. write the plugin README with overview and setup instructions
2. Document component triggers and typical use cases
3. Add examples for complex workflows
4. Include settings configuration examples if applicable

## Reference Examples

Simple component shapes (a command, a skill, an agent) deploy per the
component guidance — `references/command/overview.md`, `references/skill/overview.md`,
`references/agent/overview.md` — using the native formats in `references/harness/`. The
plugin-level formats (manifest, hooks registration, MCP config) are in this
skill's routing file.

## Cross-References

Related domain guides for component development:
- `references/command/overview.md` — Slash command structure and best practices
- `references/agent/overview.md` — Agent creation and system prompt design
- `references/skill/overview.md` — Skill structure, progressive disclosure, bundled resources
- `references/hook/overview.md` — Hook event types, prompt-based vs. command hooks
- `references/mcp/overview.md` — MCP server integration into plugins

Validation agents:
- `skill-reviewer` — Review skills for quality and best practices
- `plugin-validator` — Validate complete plugin structure and manifest

## See Also

- `references/plugin/component-patterns.md` — Common patterns for each component type
- `references/plugin/manifest-reference.md` — Complete `plugin.json` field reference
- `references/plugin/parsing-techniques.md` — Parsing the per-project settings file
- `references/plugin/real-world-examples.md` — Real production plugin patterns
