# Trigger Types — Reference (routing-indexed)

The full trigger-type classification (keyword, intent pattern, file path,
content pattern), configuration shapes, and best practices belong to the
**claude-code-native** auto-activation system (`skill-rules.json` +
hook wiring). They now live in the **claude-code routing file**:
[`harness/claude-code.md`](harness/claude-code.md) (sections "Trigger types"
and "Skill auto-activation"). read it from there; the exact configuration
shapes drift between versions — mirror-verify against the harness's installed
examples.

On the shared-convention harnesses there is no trigger-config system — the
`description` field is the activation mechanism — so the config side is
skip-and-note; the four trigger *families* still exist as concepts (see the
Triggers and Hooks section of [SKILL.md](../SKILL.md)).

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — full trigger-type guide + patterns
- [`PATTERNS_LIBRARY.md`](PATTERNS_LIBRARY.md) — copy-paste-ready patterns (routing-indexed)
- [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) — debugging (routing-indexed)
- [SKILL.md](../SKILL.md) — the main skill guide
