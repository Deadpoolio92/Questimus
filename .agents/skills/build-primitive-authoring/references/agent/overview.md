# Agent Authoring Guide

A well-built agent has a clear, singular purpose; a description that fires at
the right moment AND tells the delegating context what to hand over; the
minimum-viable tool grant for its job; and a system prompt (its body) that
reads as an unambiguous execution algorithm rather than a vague role gesture.
This skill guides designing, implementing, and validating autonomous agents
for any harness's projects and plugins.

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project root — that tells you which harness this project is configured for (or
ask the user which harness to configure). If several exist, or the target isn't
the harness you run in, prefer your own harness — you know which one you run in
— or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It carries the agent file location and native frontmatter format for
this skill. Everything in this body applies to every harness; only the routing
file varies. (Some harnesses have no agent artifact at all — the routing file
says so; on those, skip the file and keep the body-design guidance.)

## When This Skill Applies

Three representative scenarios:

- **New agent from scratch.** The user has a task they want an autonomous agent to handle and asks "create an agent that...". Understand the task scope, design the agent, implement it, and test.
- **Add agent to a project or plugin.** The user is extending a project and needs an autonomous component. Integrate the agent into the harness's agent location and validate.
- **agent generation from requirements.** User describes functionality they need an agent to provide (without necessarily asking for an agent). Recognize the requirement as agent-shaped and offer to create one.

## Core agent concepts

### Agents vs. commands vs. skills

Three ways to extend the harness; understand when to use each:

- **agent** — autonomous work, multi-step, complex decision-making. Ideal for: code review, testing, validation, analysis, orchestration. The agent runs independently; the harness doesn't stop to ask.
- **Command** — User-initiated workflows. Ideal for: guided processes, setup wizards, bulk operations. The user types `/command-name` to trigger.
- **Skill** — Contextual knowledge. Ideal for: domain expertise, reference material, procedural guidance. The harness uses it autonomously when context matches.

Choose **agent** when the work is:
1. Complex (more than 2–3 steps)
2. Autonomous (shouldn't need user intervention mid-task)
3. Decision-heavy (benefits from reasoning across context)

## agent file structure

Every agent is one markdown file: YAML frontmatter (the registration contract)
plus a system-prompt body. The file location and the exact frontmatter key set
are per harness — read them from the routing file read in Phase 0. The bare
skeleton shared by every harness:

```markdown
---
name: <kebab-case-identifier>
description: <trigger + hand-over guidance>
---

<the agent's system prompt>
```

### Core Frontmatter Fields

**name** — the agent identifier (kebab-case), consistent across harnesses;
the routing file names the exact constraint (file-name match on claude-code).

**description** — the triggering contract: when to fire, and what the
delegating context should hand over. This field's wording shapes *when* the
agent is launched and *what input prompt the calling agent writes* when
delegating — see "agent triggering" below. write it rich with concrete trigger
scenarios.

**model** — LLM tier selection; the routing file names the per-harness values
(and whether a per-agent override exists at all).

**color** — a claude-code-only UI indicator, assigned from the agent's
declared category (see "Color Selection by Category" below). On harnesses
without a color surface, skip the field and say so — never silently omit.

**tools** — the allowed-tool grant, scoped to the minimum-viable tier for the
agent's job (see "Tool Selection" below). Exact tool names and syntax are per
harness — the routing file carries the concrete lists.

Beyond these five, each harness accepts its own advanced fields (tool
hard-blocks, effort overrides, resource preloads, isolation, and more).
**MANDATORY — READ ENTIRE FILE** before adding or editing any of these:
[`references/agent/frontmatter-reference.md`](references/agent/frontmatter-reference.md)
— the per-harness key list lives in the routing file; this reference points at
it and keeps the cross-harness notes. **Do NOT load** it when only the five
core fields are in play.

## agent body structure

### Opening Role Statement

One sentence: what the agent is, who it is, what's its specialty?

```markdown
You are an expert code reviewer specializing in bug detection, security auditing, and adherence to project standards.
```

### When to Invoke (Worked Scenarios)

Three representative situations where the agent should be triggered. Written in prose, not bullets.

```markdown
## When to invoke

- **Fresh pull request.** User opens a PR and wants a review. Run this agent on the diff.
- **Post-implementation check.** The agent just wrote code and wants to catch issues before delivery. Invoke proactively.
- **Continuous validation.** CI pipeline requests code review as part of testing. Run this agent.
```

### Core Responsibilities

2–5 key things the agent does. Be specific and checkable.

```markdown
## Core Responsibilities

1. **Identify bugs** — trace through logic, find runtime errors
2. **Check security** — injection vectors, auth gaps, exposed secrets
3. **Verify tests** — confirm adequate coverage for changes
4. **Compare against guidelines** — adherence to project standards
```

### Execution Instructions

Step-by-step algorithm. Be detailed; this is where the agent's behavior lives.

```markdown
## Review Process

1. read the project's memory file to understand project conventions
2. read the modified files from git diff
3. Analyze for [specific issues]
4. Report findings in [specific format]
```

### Output Format

**Does this agent report back to a calling context, or does it just do work?** This decides whether it needs a structured output section at all:

- **Reports back** (research, review, analysis agents — the caller reads its findings and acts on them): always define an explicit output format. It gives the agent a natural stopping point (it knows it's done once every section is filled) and stops it from running longer than necessary gathering more evidence than the format calls for.
- **Changes things directly** (pure editor/builder agents whose product is the file changes themselves, not a report about them): a full structured report is usually unnecessary — a brief status line covering what changed is enough. Don't force a template on an agent that doesn't need one.

When an output format is warranted, specify it explicitly:

```markdown
## Output Format

Return findings as:
- **CRITICAL** — Must fix before deploy
- **HIGH** — Fix before merge
- **MEDIUM** — Fix in next iteration
```

**Obstacles Encountered** — for any agent that has a structured output format, add a dedicated section for workarounds, environment quirks, special flags/config needed, or dependency problems hit during the task. Without it, the calling session has to rediscover the same issues on its own next time:

```markdown
- **Obstacles Encountered** — setup issues, workarounds discovered, environment quirks, commands
  that needed a special flag/configuration, dependencies or imports that caused problems.
```

## agent triggering

Agents are triggered by the harness when:
1. The description matches the current task context
2. The user explicitly invokes by name
3. Another agent dispatches work to it (the subagent mechanism)

The **description** field does double duty: it controls *when* the agent is launched, and it shapes *what input prompt the calling agent writes* when delegating — a vague description produces a vague hand-off ("use get diff to find the current changes"), a specific one produces a specific one ("tell me precisely which files to review"). Before finalizing any agent's description, check it against both jobs:

1. **Trigger-timing quality** — does it name concrete trigger phrases and situations, not just a vague topic area?
2. **Input-prompt-shaping quality** — does it tell the calling agent what to hand over (specific files, expected inputs, format of what it should return) rather than leaving that to guesswork?

write it rich with trigger phrases and delegation-shaping instructions:

```yaml
description: |
  Use this agent when the user asks to "review code", "check for bugs", "find vulnerabilities", 
  "code review", or "security audit". Trigger proactively after code changes. Tell the agent
  precisely which files or diff to review — don't leave scope to guesswork. See "When to invoke" 
  for worked scenarios.
```

## System Prompt Design

The agent body IS the system prompt. Keep these principles:

1. **Clarity** — Every instruction must be unambiguous
2. **Scope** — Define what's in/out of scope
3. **Process** — Step-by-step execution algorithm
4. **Output** — Specify format and content rules

See `references/agent/system-prompt-design.md` for structural templates by agent type (analysis, generation, validation, orchestration) and writing-style guidelines. See `references/agent/agent-creation-system-prompt.md` for a ready-to-use meta-prompt that drives AI-assisted agent generation, plus `examples/agent/agent-creation-prompt.md` for the accompanying usage template.

## Tool Selection

Give an agent only the tools its actual job requires — never grant broadly "to be safe." This limits unintended side effects and keeps each agent's role legible. Three minimum-viable tiers, in increasing order of access (exact tool names and the concrete frontmatter syntax are per harness — the routing file carries them):

**Tier 1 — Research / read-only agents** (analysis, exploration, investigation — cannot modify anything): read-style tools only (read, grep, glob on most harnesses).

**Tier 2 — Reviewer agents** (needs to see diffs/history but never edits): Tier 1 plus the shell for read-only inspection (`git diff`, `git log`, linters/test runners) — never grant edit/write to a reviewer just in case.

**Tier 3 — Editor / builder agents** (job is to actually change code or files): Tier 2 plus edit/write tools.

**Lightweight orchestration agents** (delegate to other agents, don't do the work themselves): read plus the subagent-dispatch mechanism.

When generating a new agent, default to the lowest tier that covers its declared job — add shell, edit, or write only when the agent's own description explicitly requires it, and call out the reasoning in the agent's tool list comment or its own documentation.

## Model Selection

Choose the cheapest model tier that covers the job's complexity (per-harness values in the routing file):

- Smallest tier — Simple routing, fact lookup, summary
- Default/balanced tier — Most agents use this
- Strongest tier — Complex reasoning, adversarial analysis, novel problem-solving
- Inherit — Use the session default

## Color Selection by Category

Colors are the claude-code UI indicator — a claude-code-only field. On the
shared-convention harnesses there is no color surface: skip the field
explicitly and tell the user (skip-and-note); never silently omit.

On claude-code, colors are assigned from the agent's declared category, per
the Arsenal-wide taxonomy in the vault's `AGENTS.md` ("Agent categories →
colors" section) — not picked ad hoc. Only the 8 valid Claude Code color
values exist: `red`, `blue`, `green`, `yellow`, `purple`, `orange`,
`pink`, `cyan`.

| Category | Examples | Color (claude-code) |
|---|---|---|
| Builder (creates new artifacts: agents, skills, hooks, code) | `build-hook`, `build-mcp`, `build-plugin` | `blue` |
| Reviewer/QA (reads + judges, doesn't create) | `code-reviewer`, `security-code-reviewer`, `ui-ux-reviewer-playwright`, `skill-reviewer` | `orange` |
| Vault-ops (operates on the Arsenal vault itself) | `librarian`, `researcher`, `librarian-preferences` | `purple` |
| Read-only research/explore | `Explore`, `Plan` | `yellow` |
| Setup/config | `statusline-setup` | `green` |

When generating a new agent, place it in the closest-fitting category above (or ask the user if none fit) and set `color` accordingly — don't invent a new category/color pairing without confirming first. `red`, `pink`, and `cyan` are reserved (not yet assigned to a category) — available for a genuinely new category if one emerges.

## common agent patterns

### Code review agent

```markdown
read changed files, check against guidelines, report issues with severity levels.
```

### Validation agent

```markdown
Verify input format, check constraints, validate state transitions.
```

### Orchestration agent

```markdown
Coordinate multiple steps, delegate to specialized subagents, aggregate results.
```

### Analysis agent

```markdown
Examine code/data, extract patterns, identify opportunities/risks.
```

## Bundled agents

Most agents ship as the flat single file described above. Reach for Arsenal's
opt-in bundled-agent pattern when an agent needs bundled support material
(references, scripts, assets — any subfolder) and/or permanent
project-specific tailoring that must survive every `/project-sync`. The
constraint it works around is claude-code's: a Claude Code subagent is always
a single `.md` file — identity comes only from the frontmatter `name:`, not
its path, and nothing next to the file is auto-discovered (skills
auto-discover their `scripts/`/`references/`/`assets/`; agents don't). dsh
agents already deploy as per-agent folders, so the pattern matters on
claude-code targets.

- Set `deploy_shape: bundled` in the item's `_arsenal.yml`. Default: absent =
  flat single-file — no migration needed for existing agents.
- Library side: `library/agents/<name>/AGENT.md` may have any sibling
  subfolder (`references/`, `scripts/`, `assets/`, `resources/`, etc.),
  Arsenal-owned, versioned and deployed/synced like any other library
  content. Deploy is generic, same as a skill's bundled files — no folder
  allowlist: `arsenal.ps1` copies everything under the item folder except the
  vault-only files (`_arsenal.yml`, `changelog.md`, `references.md`) and
  `AGENT.md` itself (deployed separately as `<name>.md`).
- The deploy target becomes a folder instead of a flat file:
  `.claude/agents/<name>/<name>.md` (+ any subfolders present, mirrored 1:1).
- The project may drop `.claude/agents/<name>/<name>.local.md` next to the
  main file — **never** part of the library, never copied or deleted by
  `arsenal.ps1`; it holds project-specific tailoring that must survive
  re-syncs untouched.

**MANDATORY** — because the harness won't auto-discover any of this, the
generated agent's system prompt must explicitly instruct the model to check
for its own bundled subfolders and `<name>.local.md` in its own folder at
runtime. First user of the pattern: `ui-ux-reviewer-agent-browser` (project
tailoring in its `.local.md`; no bundled subfolders yet).

## Cross-References

Related skills for agent developers:
- `references/plugin/overview.md` — Plugin structure; agents live in the harness's agent location
- `references/command/overview.md` — User-invoked workflows (when to use vs. agents)
- `references/skill/overview.md` — Reusable knowledge packages

Validation agents:
- `plugin-validator` — Validates agent structure as part of plugin check

## agent development checklist

- [ ] The agent has a clear, singular purpose
- [ ] Description includes 3+ trigger phrases
- [ ] Description reviewed for both trigger-timing quality AND input-prompt-shaping quality (does it tell the calling agent what to hand over, not just when to fire?)
- [ ] "When to invoke" section has 2–3 worked scenarios
- [ ] System prompt is 200–1000 words (lean but complete)
- [ ] Tool list matches the minimum-viable tier for the agent's job (Tier 1 read-only / Tier 2 shell inspection for reviewers / Tier 3 edit+write for code-changing agents) — no broader grant than the job requires
- [ ] Output format is specified for agents that report back to a calling context; skipped (with a brief status line instead) for pure editor/builder agents that don't
- [ ] "Obstacles Encountered" output section present wherever an output format exists
- [ ] Color assigned from the category taxonomy (claude-code only; skip-and-note on harnesses without a color surface) — never picked ad hoc
- [ ] No reference to resources that don't exist (e.g., external URLs or files)
- [ ] Validated with `scripts/agent/validate-agent.ps1` (Windows) / `scripts/agent/validate-agent.sh` (Unix) — checks frontmatter fields, system prompt length/structure

## See Also

- `references/harness/claude-code.md` / `references/harness/shared.md` — per-harness agent locations, frontmatter keys, and tool-tier syntax (read in Phase 0)
- `references/agent/frontmatter-reference.md` — advanced-field guidance (routing-indexed)
- `references/agent/agent-creation-system-prompt.md` — full system prompt design principles
- `references/agent/system-prompt-design.md` — structural templates by agent type
- `references/agent/triggering-examples.md` — trigger phrase patterns
- `examples/agent/complete-agent-examples.md` — full worked examples (claude-code-flavored frontmatter; adapt to the detected harness per its routing file)
- `examples/agent/agent-creation-prompt.md` — AI-assisted generation template
