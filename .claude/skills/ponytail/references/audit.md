# Repo-Wide Bloat Audit Guide

Scan the whole codebase instead of a diff for over-engineering and bloat. Rank findings biggest cut first.

## Review Tags

Same standardized tags as diff review:

- `delete:` dead code, unused flexibility, speculative feature. Replacement: nothing.
- `stdlib:` hand-rolled thing the standard library ships. Name the function.
- `native:` dependency or code doing what the platform already does. Name the feature.
- `yagni:` abstraction with one implementation, config nobody sets, layer with one caller.
- `shrink:` same logic, fewer lines. Show the shorter form.

## Hunt Targets

- Dependencies the stdlib or platform already ships.
- Single-implementation interfaces and abstract base classes.
- Factories with only one product.
- Wrappers that only delegate without adding behavior.
- Files exporting only one thing.
- Dead flags, toggles, and unused config options.
- Hand-rolled stdlib equivalents.

## Output Format

One line per finding, ranked by magnitude:

`<tag> <what to cut>. <replacement>. [path]`

End with: `net: -<N> lines, -<M> deps possible without losing a check, an edge case, or clarity.`
List any protected cuts (runnable checks, trust-boundary validation, data-loss error handling, security, accessibility, hardware calibration, explicit user requests) as protected — never count them in `net:`.
If nothing to cut: `Lean already. Ship.`

## Boundaries

- **Scope**: over-engineering and complexity only. Correctness bugs, security holes, and performance are explicitly out of scope. Route them to a normal review pass.
- **Action**: Lists findings, applies nothing.
- **One-shot**: Runs on demand. "stop ponytail-audit" or "normal mode" to revert.
