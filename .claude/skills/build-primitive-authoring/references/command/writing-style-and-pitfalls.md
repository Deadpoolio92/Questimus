# Command Writing Style, Quality Checklist, and Common Pitfalls

Guidelines for writing commands that AI agents can execute autonomously without asking clarifying questions.

## Writing Form

**ALWAYS use imperative/infinitive form** (verb-first instructions), not second person.

```markdown
✅ CORRECT:
- "Run git status to check current branch"
- "Check if .PLAN.md exists before proceeding"

❌ WRONG:
- "You should run git status"
- "You need to check if .PLAN.md exists"
```

## Specificity

Be explicit and specific, not vague. "Run make lint to check for linting errors" beats "Check for errors." Include what should happen after each action ("this should show modified files in src/") and provide realistic examples instead of foo/bar placeholders.

## Making Commands Easy for Agents

- **Explicit file checks** — tell the agent exactly what to check and when, with the literal bash conditional.
- **Tool usage guidance** — be explicit about which tools to use for which operations (and which NOT to use, e.g. "run make/pytest/ruff in the shell directly — do not delegate these to a subagent").
- **Anti-patterns called out** — use "NEVER" / "DO NOT" for things the agent must avoid.
- **Conditional logic** — clear if/else structure, not implied branching.
- **Success criteria** — define exactly when to stop (pass condition, stuck condition, max-iteration condition).
- **Error handling** — report the specific command that failed, show the error, ask how to proceed rather than retrying automatically.
- **Progress tracking** — specify todo tracking (todo_write) usage: create todo entries per major step/iteration/error-category, mark complete immediately (not batched).

## Quality Checklist

Before finalizing a command, verify:

**Structure:**
- [ ] Command name is descriptive and kebab-case
- [ ] Description is concise and action-oriented (for `/help` output)
- [ ] Frontmatter includes `description` (required) and `argument-hint` if applicable

**Content:**
- [ ] Steps are numbered and clearly ordered, each with specific actionable instructions
- [ ] Tool usage and file checks are explicit
- [ ] Conditional logic uses clear if/else structure
- [ ] Anti-patterns are called out with "NEVER" or "DO NOT"
- [ ] Error handling and success criteria are explicitly defined

**Writing Style:**
- [ ] Imperative/infinitive form (not second person)
- [ ] Specific, not vague
- [ ] Includes expected outcomes
- [ ] Realistic examples (not foo/bar placeholders)

**Location (directories per harness — see the routing file):**
- [ ] Location (project vs global) is appropriate — project-level command dir vs the global command dir
- [ ] Directory exists or will be created

## Common Pitfalls

1. **Vague instructions** — "Fix any errors that appear" instead of naming the exact fix commands to run per error category.
2. **Missing error handling** — a bare "Run X / Apply fixes / Done" sequence with no branch on exit code.
3. **Ambiguous conditionals** — "Check if file exists and do something" instead of spelling out both branches.
4. **Batch operations** — fixing everything then marking all todos complete at the end, instead of marking each complete immediately after its fix.
5. **Tool confusion** — delegating a deterministic tool invocation (e.g. `make`) to a subagent instead of running it directly in the shell.
6. **Missing context** — "Create a commit and submit PRs" instead of the full context-gathering → analyze → commit → submit sequence.
7. **Poor descriptions** — a vague one-liner like "A command that helps with CI stuff" instead of an action-oriented description that reads well in `/help` output.

## Location Auto-Detection

When a command's target location (project vs global) isn't specified by the user, auto-detect it:

1. Check git repository status: `git rev-parse --is-inside-work-tree 2>/dev/null`
2. Default: in a git repo → the project-level command directory (e.g. `.claude/commands/` on claude-code; see the routing file); not in a git repo → the global command directory
3. Allow user override if they explicitly say "global"/"user-level" or "project"/"project-level"
4. Report the chosen location to the user before writing the file
