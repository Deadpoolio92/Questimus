---
name: tdd
description: Test-driven development. Use when the user wants to build features or fix bugs test-first, mentions "red-green-refactor", or wants integration tests.
allowed-tools:
  - Bash
  - Read
  - Write
  - Edit
  - Glob
  - Grep
disallowed-tools:
  - WebFetch
  - WebSearch
harness: universal
---

# Test-Driven Development

## Philosophy

**Core principle**: Tests should verify behavior through public interfaces, not implementation details. Code can change entirely; tests shouldn't.

**Good tests** are integration-style: they exercise real code paths through public APIs. They describe _what_ the system does, not _how_ it does it. A good test reads like a specification - "user can checkout with valid cart" tells you exactly what capability exists. These tests survive refactors because they don't care about internal structure.

**Bad tests** are coupled to implementation. They mock internal collaborators, test private methods, or verify through external means (like querying a database directly instead of using the interface). The warning sign: your test breaks when you refactor, but behavior hasn't changed. If you rename an internal function and tests fail, those tests were testing implementation, not behavior.

**Tautological tests** restate the implementation inside the assertion, so they pass by construction and give zero confidence. When the expected value is computed the way the code computes it — `expect(add(a, b)).toBe(a + b)`, snapshotting a figure you derived by hand the same way the code does, asserting a constant equals itself — the test can never disagree with the code: break the code wrong and the assertion breaks wrong with it. The expected value must come from an independent source of truth — a known-good literal, a worked example, the spec.

See [tests.md](references/tests.md) for examples and [mocking.md](references/mocking.md) for mocking guidelines.

## When to Use

**Always:**
- New features
- Bug fixes
- Refactoring
- Behavior changes

**Out of scope only with explicit user approval:**
- Throwaway prototypes
- Generated code
- Configuration files

Thinking "skip TDD just this once"? Stop. That's rationalization — see the guardrails below. Scope decisions are made up front, with the user; shortcuts are never self-granted mid-work.

## Anti-Pattern: Horizontal Slices

**DO NOT write all tests first, then all implementation.** This is "horizontal slicing" - treating RED as "write all tests" and GREEN as "write all code."

This produces **crap tests**:

- Tests written in bulk test _imagined_ behavior, not _actual_ behavior
- You end up testing the _shape_ of things (data structures, function signatures) rather than user-facing behavior
- Tests become insensitive to real changes - they pass when behavior breaks, fail when behavior is fine
- You outrun your headlights, committing to test structure before understanding the implementation

**Correct approach**: Vertical slices via tracer bullets. One test → one implementation → repeat. Each test responds to what you learned from the previous cycle. Because you just wrote the code, you know exactly what behavior matters and how to verify it.

```
WRONG (horizontal):
  RED:   test1, test2, test3, test4, test5
  GREEN: impl1, impl2, impl3, impl4, impl5

RIGHT (vertical):
  RED→GREEN: test1→impl1
  RED→GREEN: test2→impl2
  RED→GREEN: test3→impl3
  ...
```

## The Iron Law

```
NO PRODUCTION CODE WITHOUT A FAILING TEST FIRST
```

Write production code before the test? **Delete it. Start over.**

**Delete means delete:**
- Don't keep it as "reference"
- Don't "adapt" it while writing the tests
- Don't look at it after the tests start
- Delete means delete

Implement fresh from the tests. Period.

The one exception is a **scope decision, made out loud with the user before any code exists** — "this prototype is throwaway", "this is generated/config code, no test" — never a rule you grant yourself mid-cycle. If you catch yourself holding code you wrote before the test, the correct move is deletion, not negotiation.

## Anti-Rationalization Guardrails

| Excuse | Reality |
|--------|---------|
| "Too simple to test" | Simple code breaks. Test takes 30 seconds. |
| "I'll test after" | Tests written after pass immediately — which proves nothing. They may test the wrong thing, test the implementation instead of the behavior, or miss the edge case you forgot. You never watched it fail, so you never proved it can catch the bug. Test-first forces that failure. |
| "Tests after achieve same goals (spirit not ritual)" | Tests-after answer "what does this do?"; tests-first answer "what should this do?" Tests written after are biased by the code you already wrote — you verify the cases you remembered, not the ones you'd have discovered. Coverage without proof the tests work. |
| "Already manually tested" | Manual testing is ad-hoc: no record of what you covered, no way to re-run it when the code changes, easy to forget cases under pressure. "Worked when I tried it" ≠ comprehensive. Automated tests run the same way every time. |
| "Deleting X hours is wasteful" | Sunk cost fallacy — that time is already spent either way. The real choice: rewrite with TDD (high confidence) vs. keep it and bolt tests on after (low confidence, likely bugs). Keeping code you can't trust is the waste. |
| "Keep as reference, write tests first" | You'll adapt it. That's testing after. Delete means delete. |
| "Need to explore first" | Fine. Throw away exploration, start with TDD. |
| "Test hard = design unclear" | Listen to test. Hard to test = hard to use. |
| "TDD will slow me down" | TDD IS the pragmatic path: catches bugs before commit, prevents regressions, lets you refactor without fear. "Pragmatic" shortcuts mean debugging in production — slower, not faster. |
| "Manual test faster" | Manual doesn't prove edge cases. You'll re-test every change. |
| "Existing code has no tests" | You're improving it. Add tests for existing code. |

Red flags — STOP and start over:

- Code before test
- Test after implementation
- Test passes immediately
- Can't explain why test failed
- Tests added "later"
- Rationalizing "just this once"
- "I already manually tested it"
- "Tests after achieve the same purpose"
- "It's about spirit not ritual"
- "Keep as reference" or "adapt existing code"
- "Already spent X hours, deleting is wasteful"
- "TDD is dogmatic, I'm being pragmatic"
- "This is different because..."

**All of these mean: delete the code and start over — or stop and get the user's explicit exception.**

## Workflow

### 1. Planning

When exploring the codebase, if the project keeps a domain glossary or ADRs (naming may vary — `CONTEXT.md`, `docs/domain.md`, `docs/adr/`, etc.), read it so test names and interface vocabulary match the project's domain language, and respect any decisions recorded there. Otherwise, negotiate domain terms with the user directly.

Before writing any code:

- [ ] Confirm with user what interface changes are needed
- [ ] Confirm with user which behaviors to test (prioritize)
- [ ] Identify opportunities for deep modules (small interface, deep implementation) — the testability checks below apply regardless of what the project calls its architecture-review process
- [ ] List the behaviors to test (not implementation steps)
- [ ] Get user approval on the plan

Ask: "What should the public interface look like? Which behaviors are most important to test?"

**You can't test everything.** Confirm with the user exactly which behaviors matter most. Focus testing effort on critical paths and complex logic, not every possible edge case.

### 2. Tracer Bullet

Write ONE test that confirms ONE thing about the system:

```
RED:   Write test for first behavior → test fails
GREEN: Write minimal code to pass → test passes
```

This is your tracer bullet - proves the path works end-to-end.

### 3. Incremental Loop

For each remaining behavior:

```
RED:   Write next test → fails
GREEN: Minimal code to pass → passes
```

Rules:

- One test at a time
- Only enough code to pass current test
- Don't anticipate future tests
- Keep tests focused on observable behavior

> **Note:** "Minimal code to pass" applies strictly to each red-green cycle so tests drive every behavior. It is not a global license to skip high-likelihood edge cases or error handling — add tests for those cycles too before moving to completion.

### 4. Refactor

After all tests pass, look for [refactor candidates](references/refactoring.md):

- [ ] Extract duplication
- [ ] Deepen modules (move complexity behind simple interfaces)
- [ ] Apply SOLID principles where natural
- [ ] Consider what new code reveals about existing code
- [ ] Run tests after each refactor step

**Never refactor while RED.** Get to GREEN first.

## Watch It Fail, Watch It Pass

Each RED/GREEN cycle is **verified by running the test — never assumed.** The same protocol applies to the Tracer Bullet and every Incremental-Loop cycle above.

**After writing the test — VERIFY RED. Mandatory. Never skip.**

Run it: `npm test path/to/test.test.ts` (or your project's test command).

Confirm:
- The test **fails** (not errors)
- The failure message is what you expected
- It fails because the feature is missing — not a typo or setup error

Test passes? You're testing existing behavior. Fix the test.
Test errors? Fix the error, re-run until it fails correctly.

**After writing the code — VERIFY GREEN. Mandatory.**

Re-run the same command. Confirm:
- The test passes
- Other tests still pass
- Output is pristine (no errors, warnings)

Test fails? Fix the code, not the test.
Other tests fail? Fix them now, while the break is fresh.

A test you never watched fail proves nothing — it may test the wrong thing, test the implementation instead of the behavior, or miss the edge case you forgot. The failure is the proof of the test; the pass is the proof of the code.

When writing or changing any test, read [writing-good-tests.md](references/writing-good-tests.md) for the rules that keep tests honest: name the production change that would make the test fail — before writing it; assert real behavior, never mock behavior; keep test-only code in test utilities, out of production classes; understand a dependency's side effects before mocking it.

```dot
digraph tdd_cycle {
    rankdir=LR;
    red [label="RED\nWrite failing test", shape=box, style=filled, fillcolor="#ffcccc"];
    verify_red [label="Verify fails\ncorrectly", shape=diamond];
    green [label="GREEN\nMinimal code", shape=box, style=filled, fillcolor="#ccffcc"];
    verify_green [label="Verify passes\nAll green", shape=diamond];
    refactor [label="REFACTOR\nClean up", shape=box, style=filled, fillcolor="#ccccff"];
    next [label="NEXT\nNew behavior", shape=box];
    red -> verify_red [label="no"];
    verify_red -> green [label="yes"];
    green -> verify_green [label="no"];
    verify_green -> refactor [label="yes"];
    refactor -> verify_green [label="stay\ngreen"];
    verify_green -> next;
    next -> red;
}
```

## Checklist Per Cycle

```
[ ] Test describes behavior, not implementation
[ ] Test uses public interface only
[ ] Test would survive internal refactor
[ ] Expected values are independent literals, not recomputed from the code
[ ] Code is minimal for this test
[ ] No speculative features added
```

## Completion Checklist

Before marking work complete — feature-level, not per-cycle:

- [ ] Every new function/method has a test
- [ ] Watched each test fail before implementing
- [ ] Each test failed for the expected reason (feature missing, not a typo)
- [ ] Wrote minimal code to pass each test (per-cycle discipline; not a license to skip edge cases)
- [ ] All tests pass
- [ ] Output pristine (no errors, warnings)
- [ ] Tests use real code (mocks only if unavoidable)
- [ ] Edge cases and errors covered

```
Production code → test exists and failed first
Otherwise → not TDD
```

Can't check all the boxes? You skipped a step — go back, or stop and get the user's explicit approval for the shortcut.

## Advanced Testing Techniques

Once the core RED/GREEN/refactor loop is established, two techniques raise confidence beyond example-based tests — use them to *validate* and *extend* a suite that's already testing real behavior, not as a substitute for it.

### Mutation Testing

Validates that the existing test suite actually catches regressions, rather than just achieving coverage. A mutation-testing tool (Stryker for JS/TS, PIT for Java, mutmut for Python, cargo-mutants for Rust) systematically introduces small code changes ("mutants" — flipped arithmetic/relational/logical operators, altered conditional boundaries, mutated statements) and reruns the suite against each. A mutant that survives (tests still pass despite the behavior change) marks a gap: either a missing test or an existing test that's tautological/implementation-coupled rather than behavior-verifying — the same failure mode this skill's Philosophy section warns about.

Setup checklist:
- Pick the framework for the project's language and install/configure it against the existing test runner.
- Configure which mutation operators to run (arithmetic, relational, logical, conditional-boundary, statement) — start narrow, expand once the workflow is trusted.
- Enable parallel execution and incremental/file-filtered runs — full mutation runs are expensive; incremental mode (mutating only changed files) keeps it usable in CI.
- Set a mutation-score threshold as a quality gate, and track surviving mutants over time rather than chasing 100% — a rising trend of dismissed survivors is itself a signal to inspect.
- Wire into CI as a reporting step first; only make it a hard gate once the team trusts the signal (early false-positive noise from equivalent mutants — code changes that can't actually be observed by any test — otherwise erodes trust in the gate).

### Property-Based Testing

Complements example-based tests by generating many inputs against a stated invariant, rather than hand-picking cases. Best suited to code with mathematical properties, round-trip behavior (serialize/deserialize, encode/decode), or business invariants (e.g., "total after discount is never negative", "sorting is idempotent") — not a wholesale replacement for behavior-driven example tests.

Setup checklist:
- Pick the framework for the language (fast-check for JS/TS, Hypothesis for Python, QuickCheck for Haskell, proptest for Rust, test.check for Clojure).
- Identify properties before writing generators: symmetries (A then B then A⁻¹ returns the start state), round-trips, invariants that must hold for *all* valid inputs, not just the examples already covered.
- Design generators/constraints deliberately — overly-loose generators waste cycles on irrelevant inputs; overly-tight ones miss the edge cases property testing exists to find.
- Configure shrinking (minimizing a failing input to the smallest reproducing case) — this is what makes a property-test failure debuggable instead of a wall of random data.
- Integrate into the existing suite and CI the same way as any other test; keep property tests alongside, not instead of, the example-based tests for the same behavior.

**When to reach for these**: mutation testing after a suite already exists, to audit its real effectiveness before trusting it as a regression gate. Property-based testing when writing tests for logic with a checkable invariant, in addition to the concrete example tests the tracer-bullet workflow already produces.

## Existing Code Without Tests

TDD still applies:

- **Adding a feature or fixing a bug in existing code?** Write the failing test reproducing the problem first, follow the cycle, then implement. The test both proves the fix and prevents regression. Never fix a bug without a test.
- **Improving uncovered code?** You're bringing it under test. Adding tests for existing behavior is TDD's on-ramp — write the test that pins the behavior you're about to touch, watch it fail (or pin current behavior), then change the code.
- **Exploratory work?** Fine — throw the exploration away and start over with TDD afterwards.

When stuck:

| Problem | Solution |
|---------|----------|
| Don't know how to test | Write the wished-for API. Write the assertion first. Ask the user. |
| Test too complicated | Design too complicated. Simplify the interface. |
| Test setup keeps growing | Extract helpers. Still complex? Simplify the design. |

## Companion Skills

`/project-execute` invokes this skill at pre-agreed seams — TDD is the engine behind the execution orchestrator. (Formerly `/implement`, retired 2026-08-29, superseded by project-execute.)
