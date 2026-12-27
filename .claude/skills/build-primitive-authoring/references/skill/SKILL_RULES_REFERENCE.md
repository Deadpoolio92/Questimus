# skill-rules.json — Reference (routing-indexed)

`skill-rules.json` is the **claude-code-native** skill auto-activation
config — a CC-only concept with no equivalent on the shared-convention
harnesses (dsh/antigravity/gemini/codex): their activation mechanism is the
`description` field itself, and guardrail-style enforcement routes through
dsh's own hooks file (mirror-verified, pre-tool only) where it exists at all.
On a shared harness, skip the artifact explicitly and tell the user — never
silently omit.

The complete schema — the TypeScript shape, the field guide, worked
guardrail/domain examples, and the validation checklist — now lives in the
**claude-code routing file**: [`harness/claude-code.md`](harness/claude-code.md)
(section "Skill auto-activation"). read it from there; never guess the exact
field set from memory — mirror-verify against the harness's installed examples
or the live docs before shipping.

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — full schema, examples, validation
- [`harness/shared.md`](harness/shared.md) — why this file is skipped elsewhere
- [SKILL.md](../SKILL.md) — the main skill guide
