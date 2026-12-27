# Common Patterns Library — Reference (routing-indexed)

The ready-to-use regex and glob trigger patterns are tied to the
**claude-code-native** auto-activation system. A copy-paste-ready set now
lives in the **claude-code routing file**: [`harness/claude-code.md`](harness/claude-code.md)
(section "Trigger types" — common intent regexes and path globs). read it from
there and customize for the target skill; validate against real prompts before
shipping.

On the shared-convention harnesses the trigger-config surface does not exist —
the `description` field is the activation mechanism — so these config
patterns are skip-and-note; the underlying trigger *families* remain useful as
description-writing concepts (see [SKILL.md](../SKILL.md)).

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — the pattern set
- [`TRIGGER_TYPES.md`](TRIGGER_TYPES.md) — the full classification (routing-indexed)
- [SKILL.md](../SKILL.md) — the main skill guide
