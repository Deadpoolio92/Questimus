# Skill Authoring Guide

A skill exists to wrangle determinism out of a stochastic system. **Predictability** — the agent taking the same _process_ every run, not producing the same output — is the root virtue; every lever below serves it.

**Bold terms** are defined in [`GLOSSARY.md`](GLOSSARY.md); look them up there for the full meaning.

## Phase 0 — Detect the Harness

Check which of `.claude/`, `.dsh/`, `.agents/`, `.gemini/` exists in the
project root — that tells you which harness this project is configured for (or
ask the user which harness to configure). If several exist, or the target isn't
the harness you run in, prefer your own harness — you know which one you run in
— or ask the user which harness to configure.

If the ask tool is unavailable, ask the same question in plain text and wait for the answer.

Then read that harness's routing file: `references/harness/<harness>.md`
(`references/harness/shared.md` when the harness is dsh/antigravity/gemini/
codex). It names where the skill package deploys and which frontmatter keys
that harness reads. Everything in this body — anatomy, invocation, writing,
hierarchy, pruning, evaluation — applies to every harness; only the routing
file varies.

## Discovery Interview (Authoring New Skills)

When creating a new skill from scratch, run a structured **Discovery Interview** before drafting files. Gather requirements iteratively across 6 focused rounds using the harness's interactive question tool (or asking in plain text if unavailable). Ask one round at a time; if the user already provided full context upfront, skip already-answered rounds rather than re-asking:

1. **Round 1: Goal & Name**
   - What problem does this skill solve or what workflow does it automate?
   - What should we call it? (Suggest a concise kebab-case name, lowercase alphanumeric with hyphens, max 64 chars).

2. **Round 2: Trigger**
   - What would someone say to trigger this? (Identify 2–3 natural language phrases).
   - Should it be user-only (`/slash-command`), autonomous/model-invocable, or both?
   - Does it accept arguments? If so, what parameters (e.g. topic, URL, file path)?

3. **Round 3: Step-by-Step Process**
   - What happens from trigger to output? Walk through step 1, step 2, etc.
   - For each step: does the agent execute directly, or delegate to a subagent or script?
   - Is it conversational (interactive back-and-forth) or a fire-and-forget task?

4. **Round 4: Inputs, Outputs & Dependencies**
   - What inputs does the skill need? (Files, API responses, user arguments, live data).
   - What does it produce? (Output files, structured data, terminal output) Where do outputs go?
   - What external tools, scripts, or APIs are required?
   - Does it require supporting references, templates, or style guides?

5. **Round 5: Guardrails & Edge Cases**
   - What could go wrong? What are the common failure modes?
   - What should this skill NOT do? Any hard boundaries?
   - Are there cost concerns? (API calls, AI image generation, etc.)
   - Any ordering or dependency constraints? (e.g., "must check X before doing Y").

6. **Round 6: Confirmation**
   Summarize understanding back to the user before generating files:
   ```markdown
   ## Skill Summary: [name]
   **Goal:** [one sentence]
   **Trigger:** `/name` + [natural language phrases]
   **Arguments:** [what it accepts, or "none"]
   **Process:**
   1. [step 1]
   2. [step 2]
   **Inputs:** [what it reads/needs]
   **Outputs:** [what it produces + where]
   **Dependencies:** [APIs, scripts, agents, references]
   **Guardrails:** [failure modes to avoid, boundaries]
   ```
   Confirm with the user ("Does this capture it? Anything to adjust?") before writing code.

## Anatomy of a Skill

Skills are modular, self-contained packages that extend the agent's capabilities by providing specialized knowledge, workflows, and tools. Think of them as "onboarding guides" for specific domains or tasks — they transform the agent from a general-purpose one into a specialized one equipped with procedural knowledge that no model can fully possess.

### What Skills Provide

1. **Specialized workflows** — Multi-step procedures for specific domains
2. **Tool integrations** — Instructions for working with specific file formats or APIs
3. **Domain expertise** — Company-specific knowledge, schemas, business logic
4. **Bundled resources** — Scripts, references, and assets for complex and repetitive tasks

### Structure

Every skill consists of a required SKILL.md file and optional bundled resources (the deployed folder of the package is per harness — the routing file read in Phase 0 names it):

```
skill-name/
├── SKILL.md (required)
│   ├── YAML frontmatter metadata (required)
│   │   ├── name: (required)
│   │   └── description: (required)
│   └── Markdown instructions (required)
└── Bundled Resources (optional)
    ├── scripts/          - Executable code (Python/bash/etc.)
    ├── references/       - Documentation intended to be loaded into context as needed
    └── assets/           - Files used in output (templates, icons, fonts, etc.)
```

**Metadata Quality:** The `name` and `description` in YAML frontmatter determine when the harness will use the skill. Be specific about what the skill does and when to use it. Use the third-person (e.g. "This skill should be used when..." instead of "Use this skill when...").

Beyond `name`/`description`, each harness accepts its own extra frontmatter keys (tool pre-approval, model override, invocation control, path-based auto-load, and more on claude-code; the shared `disable-model-invocation`/`user-invocable` on claude-code + dsh; unknown keys are ignored elsewhere) — the routing file read in Phase 0 lists the per-harness key set. **MANDATORY — READ ENTIRE FILE** before adding or editing any of these: [`references/skill/FRONTMATTER_REFERENCE.md`](references/skill/FRONTMATTER_REFERENCE.md) — a routing-indexed field guide (the schema lives in the routing file) with the unreachable-skill combination to avoid. **Do NOT load** it when only `name`/`description` are in play.

#### Scripts (`scripts/`)

Executable code (Python/bash/etc.) for tasks that require deterministic reliability or are repeatedly rewritten.

- **When to include**: When the same code is being rewritten repeatedly or deterministic reliability is needed
- **Example**: `scripts/rotate_pdf.py` for PDF rotation tasks
- **Benefits**: Token efficient, deterministic, may be executed without loading into context
- **Note**: Scripts may still need to be read by the agent for patching or environment-specific adjustments

#### References (`references/`)

Documentation and reference material intended to be loaded as needed into context to inform the agent's process and thinking.

- **When to include**: For documentation that the agent should reference while working
- **Examples**: `references/finance.md` for financial schemas, `references/mnda.md` for company NDA template, `references/policies.md` for company policies, `references/api_docs.md` for API specifications
- **Use cases**: Database schemas, API documentation, domain knowledge, company policies, detailed workflow guides
- **Benefits**: Keeps SKILL.md lean, loaded only when the agent determines it's needed
- **Best practice**: If files are large (>10k words), include grep search patterns in SKILL.md
- **Avoid duplication**: Information should live in either SKILL.md or references files, not both. Prefer references files for detailed information unless it's truly core to the skill — this keeps SKILL.md lean while making information discoverable without hogging the context window. Keep only essential procedural instructions and workflow guidance in SKILL.md; move detailed reference material, schemas, and examples to references files.

#### Assets (`assets/`)

Files not intended to be loaded into context, but rather used within the output the agent produces.

- **When to include**: When the skill needs files that will be used in the final output
- **Examples**: `assets/logo.png` for brand assets, `assets/slides.pptx` for PowerPoint templates, `assets/frontend-template/` for HTML/React boilerplate, `assets/font.ttf` for typography
- **Use cases**: Templates, images, icons, boilerplate code, fonts, sample documents that get copied or modified
- **Benefits**: Separates output resources from documentation, enables the agent to use files without loading them into context

### Progressive Disclosure Loading Levels

Skills use a three-level loading system to manage context efficiently:

1. **Metadata (name + description)** — Always in context (~100 words)
2. **SKILL.md body** — When the skill triggers (<5k words)
3. **Bundled resources** — As needed by the agent (Unlimited*)

*Unlimited because scripts can be executed without reading into the context window.

This hierarchy balances **context load** (how much tokens each skill costs) against **cognitive load** (whether you remember the skill exists). The design principle is progressive disclosure: inline what every branch of the skill needs, and push behind a pointer what only some branches reach.

## Invocation

Two choices, trading different costs:

- A **model-invoked** skill keeps a **description**, so the agent can fire it autonomously _and_ other skills can reach it (you can still type its name too). It contributes to **context load** — the description sits in the window every turn. Mechanics: omit the invocation-control key, and write a model-facing description with rich trigger phrasing ("Use when the user wants…, mentions…").
- A **user-invoked** skill strips the description from the agent's reach: only you, typing its name, can invoke it — and no other skill can. Zero context load, but it spends **cognitive load**: _you_ are the index that must remember it exists. Mechanics: set the invocation-control key to its restrictive value; the `description` becomes human-facing — a one-line summary, trigger lists stripped.

Pick model-invocation only when the agent must reach the skill on its own, or another skill must. If it only ever fires by hand, make it user-invoked and pay no context load.

(`disable-model-invocation` is the shared claude-code/dsh key — whether other harnesses control this and how is in the routing file.)

When user-invoked skills multiply past what you can remember, that piled-up cognitive load is cured by a **router skill**: one user-invoked skill that names the others and when to reach for each.

## Writing the description

A model-invoked **description** does two jobs — state what the skill is, and list the **branches** that should trigger it. Every word increases **context load**, so a description earns even harder pruning than the body:

- **Front-load the skill's leading word** — the description is where it does its invocation work.
- **One trigger per branch.** Synonyms that rename a single branch are **duplication** — "build features using TDD … asks for test-first development" is one branch written twice. Collapse them; keep only genuinely distinct branches.
- **Cut identity that's already in the body.** Keep the description to triggers, plus any "when another skill needs…" reach clause.

## Information hierarchy

A skill is built from two content types — **steps** and **reference** — that mix freely: a skill can be all steps, all reference, or both. The core decision is which to use and where each sits on the **information hierarchy**, a ladder ranked by how immediately the agent needs the material:

1. **In-skill step** — an ordered action in `SKILL.md`, the primary tier: what the agent does, in order. Each step ends on a **completion criterion**, the condition that tells the agent the work is done. Make it _checkable_ (can the agent tell done from not-done?) and, where it matters, _exhaustive_ ("every modified model accounted for", not "produce a change list") — a vague criterion invites **premature completion**.
2. **In-skill reference** — a definition, rule, or fact in `SKILL.md`, consulted on demand. Often a legitimately flat peer-set (every rule of a review on one rung) — a fine arrangement, not a smell. _This skill is all reference._
3. **External reference** — reference pushed out of `SKILL.md` into a separate file, reached by a **context pointer**, loaded only when the pointer fires. (Spans _disclosed_ reference — a sibling file like `GLOSSARY.md`, still part of the skill — through fully **external reference** that lives outside the skill system and any skill can point at.)

A demanding completion criterion drives thorough **legwork** — the digging the agent does within the work — whether the skill has steps or not, since "every rule applied" binds flat reference just as "every step done" binds a sequence.

Push too little down and the top bloats; push too much and you hide material the agent actually needs. That tension is the whole decision.

**Progressive disclosure** is the move down the ladder — out of `SKILL.md` into a linked file — so the top stays legible. Mechanics: a linked `.md` file in the skill folder, named for what it holds (this skill discloses its full definitions to `GLOSSARY.md`). Some skills are used in more than one way, and each distinct way is a **branch** — different runs taking different paths through the skill. Branching is the cleanest disclosure test: inline what every branch needs, and push behind a pointer what only some branches reach. A **context pointer**'s _wording_, not its target, decides when and how reliably the agent reaches the material.

Where the ladder decides _how far down_ a piece sits, **co-location** decides _what sits beside it_ once there: keep a concept's definition, rules, and caveats under one heading rather than scattered, so reading one part brings its neighbours with it.

## When to split

**Granularity** is how finely you divide skills, and each cut spends one of the two loads, so split only when the cut earns it. Two cuts:

- **By invocation** — split off a **model-invoked** skill when you have a distinct **leading word** that should trigger it on its own, or another skill must reach it. You pay **context load** for the new always-loaded **description**, so that independent reach has to be worth it.
- **By sequence** — split a run of **steps** when the steps still ahead (a step's **post-completion steps**) tempt the agent to rush the one in front of it (**premature completion**). Keeping them out of view encourages the agent to do more **legwork** on the current task.

## Pruning

Keep each meaning in a **single source of truth**: one authoritative place, so changing the behaviour is a one-place edit.

Check every line for **relevance**: does it still bear on what the skill does?

Then hunt **no-ops** sentence by sentence, not just line by line: run the no-op test on each sentence in isolation, and when one fails, delete the whole sentence rather than trim words from it. Be aggressive — most prose that fails should go, not be rewritten.

## Extraction over abstraction

A skill's knowledge delta is decided at birth: extract it from validated work — "based on this conversation, build me a skill", said after a session where the workflow actually ran end to end — rather than designing it from the abstract. A skill designed in the abstract encodes guesses; one extracted from validated work encodes evidence. The distillation captures the tools used, the sequence, and the corrections made along the way — the corrections are the payload no abstract design can invent.

Growth holds to the same evidence bar: keep a _gotchas section_ in the skill and extend it only when a real session surfaces a real edge case — never pre-write failure cases nobody has hit.

The rationale underneath: an LLM is a _ghost_, not an _animal_ — it has no motivational state, so pleading, encouragement, and motivational framing move nothing. The only reliable lever is changing what the output is checked against; extraction and gotcha-logging are verification-loop moves, not persuasion moves.

## Leading words

A **leading word** is a compact concept already living in the model's pretraining that the agent thinks with while running the skill (e.g. _lesson_, _fog of war_, _tracer bullets_). Repeated throughout the text (though not necessarily - a strong leading word might only be needed once), it accumulates a distributed definition and anchors a whole region of behaviour in the fewest tokens, by recruiting priors the model already holds.

It serves predictability twice. In the body it anchors _execution_: the agent reaches for the same behaviour every time the word appears. In the description it anchors _invocation_: when the same word lives in your prompts, docs, and code, the agent links that shared language to the skill and fires it more reliably.

Hunt for opportunities to refactor skills to use leading words. A triad spelled out at three sites (**duplication**), a description spending a sentence to gesture at one idea — each is a passage begging to **collapse** into a single token. Examples include:

- "fast, deterministic, low-overhead" -> _tight_ — one quality restated across a phase — into a single pretrained word (a _tight_ loop).
- "a loop you believe in" -> _red_ — converts a fuzzy gate into a binary observable state (the loop goes _red_ on the bug, or it doesn't).

You win twice over: fewer tokens, _and_ a sharper hook for the agent to hang its thinking on. Assume every skill is carrying restatements that leading words retire — go find them.

## Failure modes

Use these to diagnose issues the user may be having with the skill.

- **Premature completion** — ending a step before it's genuinely done, attention slipping to _being done_. Defence, in order: sharpen the completion criterion first (cheap, local); only if it is irreducibly fuzzy _and_ you observe the rush, hide the post-completion steps by splitting (the sequence cut).
- **Duplication** — the same meaning in more than one place. Costs maintenance and tokens, and inflates a meaning's prominence on the ladder past its real rank.
- **Sediment** — stale layers that settle because adding feels safe and removing feels risky. The default fate of any skill without a pruning discipline.
- **Sprawl** — a skill simply too long, even when every line is live and unique. Hurts readability and maintainability and wastes tokens. The cure is the ladder: disclose **reference** behind pointers, and split by **branch** or sequence so each path carries only what it needs.
- **No-op** — a line the model already obeys by default, so you pay load to say nothing. The test: does it change behaviour versus the default? A weak leading word (_be thorough_ when the agent is already thorough-ish) is a no-op; the fix is a stronger word (_relentless_), not a different technique.

## Triggers and Hooks

Skills are reached through the harness's trigger layer, and a guardrail-style skill can be enforced by its hook layer. Both are **per harness** — the routing file read in Phase 0 names the exact events, config files, trigger types, and exit-code mechanics (claude-code: trigger types + `skill-rules.json` + hook events registered in settings; dsh: its own hooks file, pre-tool only; antigravity/gemini/codex: none in scope — skip-and-note). Knowing both matters when the skill isn't activating, or when a guardrail needs to physically block a tool call rather than just suggest.

**Trigger families** (how a skill gets noticed) recur across harnesses; how each is configured on your harness is in the routing file:
- **Keyword** — explicit topic words in the prompt.
- **Intent pattern** — a regex over implicit action phrasing ("(create|add).*?something"), catches paraphrases keywords miss.
- **File path** — glob-based, fires from what's being edited rather than what's said.
- **Content pattern** — regex over file contents, catches technology/format signals keywords and paths both miss.

**Enforcement levels** for guardrail-style skills (the exit-code mechanics differ per harness — routing file):
- **BLOCK** — physically prevents the edit/write. Reserve for critical mistakes (data integrity, security).
- **SUGGEST** — reminder injected pre-prompt, advisory only. The common case for domain skills.
- **WARN** — low-priority advisory, rarely used.

**Session tracking**: a guardrail shouldn't nag every matching call in the same session — track "already shown" state per session (state file keyed by session id) so it fires once, not on every matching tool call. Pair with narrow, deliberate skip conditions (a file marker like `// @skip-validation`, or an env var for emergency disable) — sparingly, since overuse defeats the guardrail's purpose.

**Testing**: before documenting a new trigger or hook, actually fire it — pipe a representative prompt or tool-call payload through the hook script and confirm the exit code/output match intent. Untested trigger patterns are a common source of false positives and silent non-activation.

**MANDATORY — READ ENTIRE FILE** when building or debugging the trigger/hook layer on claude-code: [`references/skill/HOOK_MECHANISMS.md`](references/skill/HOOK_MECHANISMS.md) (hook flows, exit-code table, session state), [`references/skill/TRIGGER_TYPES.md`](references/skill/TRIGGER_TYPES.md) (full trigger classification), [`references/skill/PATTERNS_LIBRARY.md`](references/skill/PATTERNS_LIBRARY.md) (copy-paste-ready trigger regex/glob patterns), [`references/skill/SKILL_RULES_REFERENCE.md`](references/skill/SKILL_RULES_REFERENCE.md) (the `skill-rules.json` schema), and [`references/skill/TROUBLESHOOTING.md`](references/skill/TROUBLESHOOTING.md) (systematic debugging) — all claude-code-scoped and routing-indexed to `references/harness/claude-code.md`; the trigger/hook mechanism itself lives there. On the shared harnesses, the routing file carries the equivalents (or the skip-and-note for what has none). [`references/skill/ADVANCED.md`](references/skill/ADVANCED.md) holds forward-looking ideas for the claude-code auto-activation system — **do NOT load** unless designing beyond the current mechanism.

## Evaluating Skills

A skill's worth is its **knowledge delta**: `Expert-only knowledge − What the agent already knows`. Before scoring anything, classify each section as **Expert** (the agent genuinely doesn't know this — keep), **Activation** (the agent knows but a brief reminder helps — keep if brief), or **Redundant** (the agent definitely knows this — delete). A good skill runs >70% Expert, <20% Activation, <10% Redundant.

**8-dimension rubric (120 points)** — score each with one-line evidence, then grade on percentage (A ≥90%, B 80-89%, C 70-79%, D 60-69%, F <60%):

| Dimension | Points | Core question |
|---|---|---|
| Knowledge Delta | 20 | Every paragraph earning its tokens, or explaining basics the agent already knows? |
| Mindset + Appropriate Procedures | 15 | Does it shape *how to think*, and supply domain procedures the agent wouldn't know — not just generic steps? |
| Anti-Pattern Quality | 15 | Specific NEVER list with non-obvious reasoning, or vague "be careful" warnings? |
| Specification Compliance | 15 | Does the description alone (WHAT + WHEN + KEYWORDS) tell the agent exactly when to fire — remember the agent sees only the description before triggering? |
| Progressive Disclosure | 15 | Reference material behind pointers with embedded loading triggers ("MANDATORY — READ", "Do NOT load"), not dumped or orphaned? |
| Freedom Calibration | 15 | Does specificity match task fragility — high freedom for creative work, low freedom for one-wrong-byte-corrupts-it operations? |
| Pattern Recognition | 10 | Does it cleanly fit an established shape (Mindset ~50 lines / Navigation ~30 / Philosophy ~150 / Process ~200 / Tool ~300)? |
| Practical Usability | 15 | Decision trees, working examples, fallbacks, and edge cases — or gaps an agent would stall on? |

**Common failure patterns** worth naming when reviewing a skill: *The Tutorial* (explains basics), *The Dump* (everything crammed into SKILL.md, no disclosure), *The Orphan References* (reference files that exist but are never triggered into context), *The Checkbox Procedure* (mechanical steps instead of a thinking framework), *The Vague Warning* (unspecific "be careful" instead of a reasoned NEVER), *The Invisible Skill* (great content, but the description never fires it), *The Wrong Location* ("when to use" written in the body instead of the description, where the agent can't see it pre-trigger), *The Over-Engineered* (README/CHANGELOG/CONTRIBUTING bloat that belongs to a software project, not a skill), *The Freedom Mismatch* (rigid scripts for creative tasks, or vague guidance for fragile ones).

**Evaluation protocol**: (1) first-pass knowledge-delta scan, tagging each section E/A/R; (2) structure check (frontmatter validity, line count, reference-file inventory, pattern fit, presence of loading triggers); (3) score each of the 8 dimensions with quoted evidence; (4) sum to a total/grade; (5) write up as summary + dimension table + critical issues + top-3 improvements.

The meta-question for any skill under review: *would an expert in this domain, reading it, say "yes, this captures knowledge that took me years to learn"?* If no, it's compressing what the agent already knows — garbage compression, however well-formatted.

See [`references/skill/SKILL_RULES_REFERENCE.md`](references/skill/SKILL_RULES_REFERENCE.md) for the `skill-rules.json` schema referenced by Specification Compliance, and [`references/skill/TROUBLESHOOTING.md`](references/skill/TROUBLESHOOTING.md) for fixing skills that score poorly on Progressive Disclosure or Pattern Recognition — both claude-code-scoped (the schema now lives in `references/harness/claude-code.md`).
