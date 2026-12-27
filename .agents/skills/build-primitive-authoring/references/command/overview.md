# Build Commands

## Overview

Slash commands are frequently-used prompts defined as Markdown files that the
harness executes during interactive sessions. Commands are user-invoked
(slash-typed by the user) and typically trigger guided workflows, validation, or
automation.

**Key concepts:**
- User-invoked workflows (vs. skills, which the harness fires autonomously)
- Markdown file format with YAML frontmatter
- Dynamic arguments (user-provided input interpolated into the command body)
- Interactive user input for choices, confirmations, and free text
- Shell execution for deterministic operations
- Progressive disclosure via references and scripts

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project root — that tells you which harness this project is configured for (or
ask the user which harness to configure). If several exist, or the target isn't
the harness you run in, prefer your own harness — you know which one you run in
— or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It carries the command directory, the frontmatter keys, and the
argument/interaction specifics for the detected harness. Everything in this
body applies to every harness; only the routing file varies.

## Command File Structure

File location: per harness — the routing file names the command directory
(claude-code: `.claude/commands/<name>.md`, or `commands/<name>.md` inside a
plugin).

### Basic Structure

```markdown
---
description: Brief description of what the command does
---

# Command Title

Instructions for the agent on how to execute this command.
```

### Complete Example

```markdown
---
description: Review a pull request for code quality and adherence to project guidelines
argument-hint: [pull-request-number]
allowed-tools: ["bash", "read", "grep"]
---

# Code Review Command

You will review a pull request for:
1. Adherence to the project memory file's guidelines
2. Code quality and maintainability
3. Test coverage
4. Performance concerns

Use git commands to fetch the PR diff, then review systematically.
```

> The frontmatter keys above are the shared command vocabulary. The exact key
> names, allowed values, and capitalization are per harness — the routing file
> carries them; mirror-verify from the harness's own installed examples before
> shipping. Never silently guess.

## Frontmatter Fields

Shared concepts; the exact per-harness key names live in the routing file:

- **description** (required) — one-line summary shown in command help
- **argument hint** — syntax hint for the user
  (`argument-hint: [pull-request-number] [--strict]`)
- **tool restrictions** — restrict which tools the command may use; scoped
  patterns like `bash(git *)` limit to a command family. Exact field name and
  per-harness scoping syntax in the routing file.
- **invocation control** — command-only vs. model-invokable. Exact field in
  the routing file.

## Dynamic Arguments

User-provided arguments are interpolated into the command body. The exact
variable is per harness (claude-code: `$ARGUMENTS` — see the routing file):

```markdown
---
description: Process a file
argument-hint: <filename>
---

# Process File

The user provided: $ARGUMENTS

Extract the filename and process it.
```

### Parsing Arguments

```bash
# Split arguments
ARGS="$ARGUMENTS"
FILENAME=$(echo $ARGS | awk '{print $1}')
OPTIONS=$(echo $ARGS | cut -d' ' -f2-)
```

(The snippet assumes the claude-code variable name — use the routing file's
variable for the detected harness.)

## User Interaction

Commands often need to gather input interactively — choices, confirmations,
free text. The interactive ask is a harness tool available to the command's
execution (per-harness name and call shape in the routing file), not a property
of the command file's frontmatter. Use it for decisions the arguments can't
carry, and always include the plain-text fallback for when the ask tool is
unavailable:

> If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

## Shell Execution

Commands can run shell scripts for deterministic work; name the shell in the
step (`bash` on Unix, `pwsh` on Windows):

```bash
npm run build
npm run test
npm run lint
```

Harness environment variables (plugin root, session id, project dir) are per
harness — the routing file carries the exact names.

## Progressive Disclosure

Keep command bodies lean by referencing external material:

```markdown
---
description: Advanced migration workflow
---

# Database Migration

See `references/migration-strategies.md` for detailed patterns.

For scripting, see `scripts/migration-runner.sh`.
```

## Command Development Workflow

### 1. Define Purpose

- What problem does this command solve?
- Who uses it (developers, end-users)?
- When is it invoked (daily, per-feature, pre-deploy)?

### 2. Design Arguments

- What input does the user provide?
- What are the required vs. optional arguments?
- How should invalid input be handled?

### 3. Design Behavior

- What are the sequential steps?
- Where should the user confirm decisions?
- Where should the command validate input?

### 4. Implement

- write lean frontmatter (keys per the routing file)
- write clear, concise instructions
- Test with example inputs
- Use the `skill-reviewer` agent for feedback

### 5. Validate

- Run the `plugin-validator` agent to check command structure
- Test with various argument combinations
- Test help text and error messages

## Reference Examples

### Simple Command Example

File: `<harness-config-dir>/commands/hello.md`

```markdown
---
description: Say hello to the user
---

Say "Hello, world!" in a friendly tone.
```

### Command with Arguments

File: `<harness-config-dir>/commands/greet.md`

```markdown
---
description: Greet a person by name
argument-hint: <name>
---

Greet the person named $ARGUMENTS warmly.
```

### Complex Command with Workflow

File: `<harness-config-dir>/commands/setup.md`

```markdown
---
description: Interactive project setup
---

# Project Setup

1. Ask the user for the project name
2. Ask for the technology stack
3. Create the project structure in the shell
4. Initialize the git repository
```

## Common Patterns

**Guided Workflow**
```markdown
Follow a step-by-step process, asking for user confirmation between steps.
```

**Data Validation**
```markdown
Check input format, validate constraints, report errors clearly.
```

**Batch Processing**
```markdown
Process multiple items, using the interactive ask tool for each one.
```

**Integration with Skills**
```markdown
Load domain-specific guidance from a relevant skill before proceeding — e.g. load build-plugin to understand plugin structure.
```

(The skill-loading mechanism is per harness — see the routing file.)

For a fuller taxonomy — Workflow Automation, Iterative Fixing, Subagent
Delegation, Simple Execution, plus advanced patterns (Multi-Subagent
Orchestration, Context File Priority, Conditional Tool Selection, Makefile
Integration, Progressive Disclosure) with a pattern-selection guide — see
`references/command/command-patterns-taxonomy.md`.

## Command Location Auto-Detection

When the target location (project vs global) isn't specified, detect it: run
`git rev-parse --is-inside-work-tree` to check for a repo, default to the
project-level command directory inside one and the global command directory
outside one (exact per-harness directories in the routing file), honor an
explicit user override ("global"/"project"), and report the chosen location
before writing the file.

## Cross-References

Related skills:
- `references/plugin/overview.md` — Plugin structure and component organization
- `references/agent/overview.md` — Autonomous multi-step work (agents vs. commands)
- `references/skill/overview.md` — Reusable knowledge packages

Validation agents:
- `plugin-validator` — Validate command structure as part of plugin validation

## See Also

- `references/harness/claude-code.md` — CC command directory, frontmatter
  schema, argument and interaction specifics
- `references/harness/shared.md` — dsh/antigravity/gemini/codex command
  handling
- `references/command/frontmatter-reference.md` — Complete field reference
- `references/command/interactive-commands.md` — Interactive user-input patterns
- `references/command/advanced-workflows.md` — Complex command workflows
- `references/command/documentation-patterns.md` — Self-documenting command structure, help text, changelogs
- `references/command/marketplace-considerations.md` — Distribution, cross-platform support, marketplace polish
- `references/command/plugin-features-reference.md` — Plugin environment variables, plugin command discovery, integration with agents/skills/hooks
- `references/command/testing-strategies.md` — Structure, frontmatter, argument, and integration testing levels
- `references/command/command-patterns-taxonomy.md` — Workflow Automation / Iterative Fixing / Subagent Delegation / Simple Execution patterns, plus advanced patterns and a selection guide
- `references/command/writing-style-and-pitfalls.md` — Imperative writing style, quality checklist, common pitfalls (with wrong/correct examples), location auto-detection
- `examples/command/simple-commands.md` — 10 standalone command examples (review, deploy, docs, git, etc.)
- `examples/command/plugin-commands.md` — 10 plugin-specific command examples (scripts, templates, agent/skill integration)
- `references/command/README.md` — Package overview and word-count map of the reference/example material above
