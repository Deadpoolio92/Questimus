# Troubleshooting — Reference (routing-indexed)

Debugging the skill auto-activation system (skills not triggering, false
positives, hooks not executing, performance) is **claude-code-native**
troubleshooting. The key flows — the trigger families and their causes, the
hook events and exit codes, session-state and state-file checks — are
condensed into the **claude-code routing file**: [`harness/claude-code.md`](harness/claude-code.md)
(sections "Trigger types" and "Hook mechanisms"). For any issue, start there
and mirror-verify the exact events/schema against the harness's installed
examples before acting — the details drift between versions.

General principles that hold everywhere:

- **Not triggering** — the trigger surface (description or config) doesn't
  name the actual phrasing, or a more specific competing artifact wins the
  routing decision.
- **Triggers too often** — the trigger surface is too generic or doesn't say
  when NOT to fire.
- **Fires in the wrong scenarios** — the trigger surface doesn't match what
  the skill actually does.
- **Hook not executing** — verify the registration (location, matchers, file
  permissions) and fire a representative payload to confirm exit code/output.

On the shared-convention harnesses the auto-activation troubleshooting surface
does not exist — skip-and-note ([SKILL.md](../SKILL.md) keeps the concepts that
do carry over).

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — the condensed flows to debug against
- [`harness/shared.md`](harness/shared.md) — shared-convention notes
- [SKILL.md](../SKILL.md) — the main skill guide
