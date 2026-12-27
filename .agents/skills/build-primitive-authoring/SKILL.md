---
name: build-primitive-authoring
description: "Author and evaluate harness primitives across all 6 domains — skills, agents, commands, hooks, MCP servers, and plugins. Dispatches to domain-specific reference paths, progressive disclosure, craft principles, validation scripts, and cross-harness routing (Claude Code, DSH, Antigravity, Gemini, OpenAI Codex)."
harness: universal
allowed-tools: [read, write, edit, glob, grep, bash, web_fetch, web_search]
disallowed-tools: []
disable-model-invocation: false
---

# Primitive Authoring Orchestrator

Authoring harness primitives requires predictable process, progressive disclosure, and adherence to harness-specific deployment contracts. This skill routes across the 6 primitive authoring domains.

> [!NOTE]
> Tool posture: `web_fetch` and `web_search` are strictly scoped to external API / protocol documentation research in Phase 1 of MCP server authoring. All other domains operate locally.

---

## Phase 0 — Detect the Harness

Check which configuration directory exists in the project root (`.claude/`, `.dsh/`, `.agents/`, `.gemini/`) to identify the active harness:
- **Claude Code**: read `references/harness/claude-code.md` for native locations, schemas, and CC-only features.
- **DSH / Antigravity / Gemini / Codex**: read `references/harness/shared.md` for shared conventions and per-harness specifics.

If ambiguous, ask the user which harness to configure. If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

---

## Phase 1 — Route by Primitive Domain

Load only the documentation and tooling needed for the selected primitive:

1. **Skill authoring** (`references/skill/overview.md`)
   - Anatomy (`SKILL.md`, `scripts/`, `references/`, `assets/`), predictability, information hierarchy.
   - Craft: Extraction over abstraction, leading words, trigger types, 8-dimension / 120-point evaluation rubric.
   - References: `references/skill/FRONTMATTER_REFERENCE.md`, `TRIGGER_TYPES.md`, `HOOK_MECHANISMS.md`, `GLOSSARY.md`.

2. **Agent authoring** (`references/agent/overview.md`)
   - Frontmatter configuration, system-prompt design as execution algorithm, and tool-tier scoping.
   - Category-to-color taxonomy, bundled agent folders (`deploy_shape: bundled`), and `<name>.local.md`.
   - Validation: Run `scripts/agent/validate-agent.ps1` (or `.sh`). Worked examples: `examples/agent/`.

3. **Command authoring** (`references/command/overview.md`)
   - Slash command markdown files, dynamic arguments (`$ARGUMENTS`, `$1`, `$2`), and shell execution.
   - Interactive input handling and testing patterns. Examples: `examples/command/`.

4. **Hook authoring** (`references/hook/overview.md`)
   - Lifecycle events (`PreToolUse`, `PostToolUse`, `Stop`, `SessionStart`), prompt vs command hooks.
   - Exit-code protocol (exit 0 allow, exit 2 block with stderr feedback), session tracking, and schema validation.
   - Validation & Linting: Run `scripts/hook/validate-hook-schema.ps1` and `scripts/hook/test-hook.ps1`.

5. **MCP server authoring** (`references/mcp/overview.md`)
   - FastMCP (Python) and TypeScript SDK servers, tool description engineering, resources, prompts.
   - Interactive widgets (MCP apps), local packaging (MCPB), and Cloudflare tunnel testing.
   - Evaluation scripts: `scripts/mcp/evaluation.py` and `connections.py`.

6. **Plugin authoring** (`references/plugin/overview.md`)
   - Claude Code plugin bundling: `plugin.json` manifest, auto-discovery of commands, agents, skills, hooks.
   - Per-project settings pattern (`<harness-config-dir>/<plugin-name>.local.md`). Validation: `scripts/plugin/validate-settings.ps1`.

---

## Phase 2 — Execution & Verification Workflow

1. **Design**: Check primitive suitability (e.g. agent vs command vs skill) before generating files.
2. **Author**: write artifacts in harness-canonical formats per the routing specifications.
3. **Validate**: Execute the relevant domain validation helper from `scripts/<domain>/` where available.
4. **Evaluate**: For skills and MCP servers, run the 8-dimension rubric or evaluation suite before concluding.
