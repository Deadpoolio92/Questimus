# SKILL.md Frontmatter — Field Reference (routing-indexed)

The complete per-harness SKILL.md frontmatter schema — which keys each harness
reads, the full Claude Code extension set with a worked example, and the
unreachable-skill combination to avoid — now lives in the **routing files**:
[`harness/claude-code.md`](harness/claude-code.md) (the full Claude Code schema
+ worked example) and [`harness/shared.md`](harness/shared.md) (dsh's key set +
skip-and-note for the harnesses that ignore the extras). read the routing file
for the detected harness before adding or editing any advanced field — never
guess a key set from memory; mirror-verify against the harness's installed
examples or its live docs before shipping.

## What holds on every harness

- Only `name` and `description` are defined by the open Agent Skills
  standard; everything else is a per-harness extension — the routing file is
  the authoritative list, kept current by the mirror/verify rule.
- A minimal skill needs only `name` + `description` plus plain markdown
  below; a pure-reference skill typically needs nothing beyond that.
- The unreachable-skill trap: on the harnesses that support both invocation
  controls, setting both to their restrictive values makes the skill impossible
  to invoke — dead weight. Never combine.

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — full Claude Code schema + example
- [`harness/shared.md`](harness/shared.md) — dsh keys + shared-convention notes
- [SKILL.md](../SKILL.md) — the main skill guide
