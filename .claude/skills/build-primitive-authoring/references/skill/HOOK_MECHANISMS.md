# Hook Mechanisms — Reference (routing-indexed)

The hook events, execution flows, exit-code behavior, session-state
management, and performance notes for the skill auto-activation system are
all **claude-code-native** mechanics (hook events registered in settings,
command hooks, `skill-rules.json`-driven flows, block-via-exit-code-2,
per-session state files). They now live in the **claude-code routing file**:
[`harness/claude-code.md`](harness/claude-code.md) (section "Hook
mechanisms"). read it from there — the exact event names, exit-code table, and
state-file layout drift between versions; mirror-verify against the harness's
installed examples rather than trusting this package's memory.

On the shared-convention harnesses these mechanisms have no equivalent: dsh's
own hooks file is pre-tool only (mirror-verified shape in [`harness/shared.md`](harness/shared.md)),
and antigravity/gemini/codex have no hook surface in scope — skip-and-note,
never silently omit.

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — full hook mechanics
- [`harness/shared.md`](harness/shared.md) — dsh hooks + skip-and-note
- [`SKILL_RULES_REFERENCE.md`](SKILL_RULES_REFERENCE.md) — the trigger-config reference (also routing-indexed)
- [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) — debugging (routing-indexed)
- [SKILL.md](../SKILL.md) — the main skill guide
