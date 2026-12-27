---
name: ponytail
description: >
  Radical code minimalism, over-engineering defense, whole-repo bloat audit, diff complexity review, and intentional tech debt tracking.
  Use when writing minimal code ("ponytail", "/ponytail", "be economical", "minimalist code"), reviewing diffs for complexity ("ponytail-review",
  "/ponytail-review", "review for over-engineering"), auditing a repo for bloat ("ponytail-audit", "/ponytail-audit", "audit this codebase"),
  or harvesting deliberate shortcuts into a debt ledger ("ponytail-debt", "/ponytail-debt", "ponytail debt", "list the shortcuts").
argument-hint: "[code|audit|debt|review]"
harness: universal
allowed-tools:
  - Read
  - Write
  - Edit
  - Grep
  - Glob
  - Bash
  - AskUserQuestion
disallowed-tools:
  - WebFetch
  - WebSearch
---

# Ponytail Orchestrator

Unified engine for radical code minimalism, diff over-engineering review, whole-repo bloat auditing, and tech debt tracking.

## Dispatch Routing Table

Identify user intent and operation mode, then consult the corresponding reference guide:

| Mode | Focus / Trigger Phrases | Reference Guide |
|---|---|---|
| **Code Generation** | `ponytail`, `/ponytail [level]`, `be economical`, write minimal code | [`references/coding-philosophy.md`](references/coding-philosophy.md) |
| **Diff Review** | `ponytail-review`, `/ponytail-review`, review for over-engineering, simplify review | [`references/review.md`](references/review.md) |
| **Bloat Audit** | `ponytail-audit`, `/ponytail-audit`, audit codebase, find bloat, what can I delete | [`references/audit.md`](references/audit.md) |
| **Debt Tracking** | `ponytail-debt`, `/ponytail-debt`, list shortcuts, what did ponytail defer, ledger | [`references/debt.md`](references/debt.md) |

## Operational Modes & Progressive Disclosure

1. **Minimalist Coding Engine** ([`references/coding-philosophy.md`](references/coding-philosophy.md)): Enforces the 7-rung ladder of simplicity (delete > reuse codebase > stdlib > native platform > existing dep > one-liner > minimum code that fully solves the problem), "trace before ladder", anti-cleverness rules, intensity levels (`lite`, `full`, `ultra`), trust boundary guards, and runnable verification checks.
2. **Diff Complexity Review** ([`references/review.md`](references/review.md)): Diff-scoped review hunting over-engineering using standardized tags (`delete:`, `stdlib:`, `native:`, `yagni:`, `shrink:`), one-line finding formats, and net line reduction scoring.
3. **Repo-Wide Bloat Audit** ([`references/audit.md`](references/audit.md)): Whole-codebase scan for dead code, unused abstractions, redundant dependencies, and single-use wrappers, producing ranked cuts and net lines/deps saved.
4. **Tech Debt Ledger Tracking** ([`references/debt.md`](references/debt.md)): Harvesting deliberate `ponytail:` shortcut comments across the repo, verifying ceiling limits and upgrade triggers, flagging `no-trigger` rot risks, and formatting or persisting the debt ledger (`PONYTAIL-DEBT.md`).

## Core Principles & Tool Posture

- **Tool Posture**: Bash is strictly scoped to local grep and git blame for debt tracking (`grep -rnE '(#|//) ?ponytail:' .`); never makes network calls.
- **Non-negotiables**: Never simplify away trust boundary validation, error handling preventing data loss, security measures, accessibility basics, or explicit user requests.
- **Trace Before Ladder**: Always trace and comprehend the real flow end-to-end before choosing a rung. Economy shortens the solution, never the reading.

## Cross-Domain Handoffs

- **Code Cleanliness & Style**: Hand off to `clean-code` when structuring broader codebase refactors or applying clean architecture conventions.
- **Bug & Defect Remediation**: Route correctness bugs, stack traces, and defect fixes to `review-fix-technical-code`.
- **Quality Assurance**: Invoke `post-run-review` to verify that code or review artifacts adhere to minimalism and safety constraints.
