# agent frontmatter — field reference (routing-indexed)

The complete per-harness agent frontmatter schema — the agent file location,
the required keys, and every advanced key with its exact syntax — now lives in
the **routing files**: [`harness/claude-code.md`](harness/claude-code.md)
(claude-code: the flat agent file and the full key set incl. `disallowedTools`,
`effort`, `permissionMode`, `mcpServers`, `skills`, `hooks`, `maxTurns`,
`memory`, `background`, `isolation`) and [`harness/shared.md`](harness/shared.md)
(dsh's per-agent folders + keys, and skip-and-note for the harnesses without an
agent artifact). read the routing file for the detected harness before adding
or editing any advanced field — never guess a key set from memory.

The `SKILL.md` "Frontmatter Fields" section covers the five fields nearly every
agent needs (`name`, `description`, `model`, `color`, `tools`). The notes
below are the harness-neutral parts that hold on every harness.

## Notes on combining fields

- **Minimum-viable grants**: add only the fields the agent's actual job
  requires, same minimum-viable principle as tool selection — a tight tool
  grant plus a hard-block list gives the tightest boundary.
- **Preload/scope fields**: resource preloads and scoped external-service
  access are "preload/scope" fields — list only what the agent's declared job
  needs.
- **Isolation + background**: file-state isolation pairs naturally with
  background execution for editor/builder agents doing file changes alongside
  other concurrent work.

## Field drift

Field names move fast as harnesses evolve — verify the current key set against
the routing file's mirror/verify rule (mirror from the harness's own installed
examples or official docs) before shipping.

## Related

- [`harness/claude-code.md`](harness/claude-code.md) — full claude-code schema + worked example
- [`harness/shared.md`](harness/shared.md) — dsh keys + skip-and-note for the other harnesses
- [SKILL.md](../SKILL.md) — the main agent-building guide (core fields, body structure, tool tiers, color taxonomy)
