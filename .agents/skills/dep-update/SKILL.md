---
name: dep-update
description: >
  Dual-ecosystem automated dependency update loop for Python (uv) and Node/npm
  projects. Audits direct dependencies and CVEs, sorts into 6 risk tiers
  (customizable via dep-update.local.md), updates one package at a time,
  inspects lockfile provenance and install/lifecycle script diffs for supply-chain
  IOCs, validates with the project's lint/typecheck/test suite, commits clean
  updates (isolating CVE bumps), and pins/logs failures with a fix plan in
  docs/dep-update-issues-YYYY-MM-DD.md. Usage: /dep-update
allowed-tools: [Read, Edit, Write, Bash, AskUserQuestion]
harness: universal
---

# Automated Dependency Update (Python `uv` & Node `npm`)

Updates direct dependencies one at a time in risk order, inspects lockfiles and lifecycle hooks for supply-chain IOCs, verifies each update with the project's full check suite, and either commits the update or pins/reverts the package and writes a self-contained fix plan. `main` is never modified directly — all work happens on a dedicated `feat/dep-update-YYYY-MM-DD` branch.

## Ecosystem Routing & Local Overrides

1. **Detect ecosystem(s) from the repo root:**
   - `pyproject.toml` / `uv.lock` → load [`references/python-uv.md`](references/python-uv.md)
   - `package.json` / `package-lock.json` → load [`references/node-npm.md`](references/node-npm.md)
   - If both exist, run Python first and Node second (or confirm order with the user).
2. **Load `dep-update.local.md` if present** (check this skill's deployed directory, `<harness-config-dir>/`, and the project root):
   - Project-specific risk tiers, protected files/directories (never modify), custom test/typecheck commands, and runtime notes (e.g., native wheel or system-library caveats) belong in `dep-update.local.md`, never hardcoded here.
   - If no `dep-update.local.md` exists, use the generic 6-tier classification and auto-detect verification commands per the ecosystem reference.

---

## Step 1 — Pre-flight checks

### 1a. Verify clean working tree
```powershell
git status --porcelain
```
If uncommitted changes exist, stop immediately and tell the user to commit or stash before running `/dep-update`.

### 1b. Discover outdated direct dependencies & CVEs
Follow the active ecosystem reference (`references/python-uv.md` or `references/node-npm.md`) to:
- Enumerate direct dependencies from the manifest (`pyproject.toml` or `package.json`), filtering out transitive-only entries.
- Run the ecosystem's vulnerability audit (`uv run pip-audit --format json` or `npm audit --json`) so any package with a known CVE is promoted to **Tier 1 (Security)**.
- If no direct dependencies are outdated, report `"All direct dependencies are up to date."` and stop.

---

## Step 2 — Build the ordered update queue

Sort outdated direct dependencies into these 6 generic risk tiers (overridden or extended by `dep-update.local.md` when present). Process Tier 1 first, Tier 6 last:

| Tier | Category | Examples / Scope |
| --- | --- | --- |
| 1 — Security | Packages with active CVEs + cryptography/auth/secrets libraries | Any CVE-flagged package, `cryptography`, `argon2-cffi`, `jose`, `better-auth` |
| 2 — Domain / Compliance | High-impact domain engines, parsers, document/tax/schema libs | XML/PDF/e-invoice/validation engines declared in `dep-update.local.md` |
| 3 — Framework Core | Web frameworks, ORMs, DB drivers, validation, templating | `fastapi`, `sqlalchemy`, `alembic`, `pydantic`, `next`, `express`, `fastify`, `drizzle-orm`, `prisma` |
| 4 — Integrations | HTTP clients, cloud/AI/payment/comms SDKs | `httpx`, `anthropic`, `openai`, `stripe`, `twilio`, cloud SDKs |
| 5 — Utilities | General libraries, schedulers, serialization, unlisted direct deps | Date/YAML/markdown/utility packages + any package not listed in `dep-update.local.md` |
| 6 — Dev Tools | Formatters, linters, typecheckers, test runners, audit CLIs | `ruff`, `mypy`, `pytest`, `eslint`, `typescript`, `vitest`, `pip-audit` |

### Present the queue and wait for confirmation
Output the planned queue (grouped by tier, marking any `[CVE: <id>]` items and already-up-to-date packages) plus the detected verification suite, and **wait for explicit user confirmation** before editing any files. *(Plain-text fallback: if `ask_user_question` / `AskUserQuestion` is unavailable, ask in plain text and wait for the reply.)*

---

## Step 3 — Create or resume the feature branch

Check whether `feat/dep-update-YYYY-MM-DD` already exists (`git branch --list feat/dep-update-YYYY-MM-DD`):
- Absent → `git checkout -b feat/dep-update-YYYY-MM-DD`
- Exists → ask the user whether to resume on `feat/dep-update-YYYY-MM-DD` (starting from the first package not yet committed in `git log --oneline`) or create `feat/dep-update-YYYY-MM-DD-2`. *(Plain-text fallback if ask tool unavailable.)*

---

## Step 4 — Per-package update loop

Repeat `4a`–`4e` for every package in queue order. Emit a status line at the end of each package (`✅ updated` or `⚠️ pinned/blocked/skipped`, `<package>  <old_version> -> <new_version>`).

- **4a. Raise manifest floor** (`pyproject.toml` or `package.json`) per ecosystem reference.
- **4b. Lock & sync safely** (`uv lock --upgrade-package` + `uv sync`, or `npm install --package-lock-only` + `npm ci --ignore-scripts`). On lock/peer-dependency conflict, skip tests and jump to `4e` (Case B).
- **4c. Supply-Chain IOC & Lifecycle Script Diff Gate (mandatory):**
  - **Node/npm:** Inspect `git diff package-lock.json` for unexpected `resolved` registry/tarball URLs or newly added `"hasInstallScript": true` flags, and inspect `preinstall`/`install`/`postinstall`/`prepare` diffs in updated `node_modules/<pkg>/package.json` (plus new transitive dependencies).
  - **Python/uv:** Inspect `git diff uv.lock` for non-official registry/tarball URLs, unexpected wheel-to-sdist shifts (executing `setup.py` / PEP 517 build hooks), or unexpected binaries/entry points.
  - **On any suspicious diff or IOC:** Stop immediately, revert uncommitted changes or isolate, and report the exact diff to the user before running any tests or scripts.
- **4d. Run the verification suite** (detected or `dep-update.local.md` configured lint, format, typecheck, test, build — stopping on first failure and capturing exit code + last 60 lines).
- **4e. Commit or Pin + Document:**
  - **CVE Isolation Rule:** Never bundle a security/CVE fix into another package's commit or a generic multi-package commit. Every CVE-resolving bump gets its own isolated commit (`fix(deps): update <pkg> <old> -> <new> (<CVE-ID>)`). If a CVE bump fails tests or hits a lock conflict, pin/revert safely, write the failure entry in `docs/dep-update-issues-YYYY-MM-DD.md`, and **route the unfixable/breaking CVE to an isolated CVE ticket** in the project's issue tracker (never leaving it buried only inside a batch summary).
  - **On success:** Commit manifest + lockfile (+ formatter-modified tracked files) in one atomic commit per package.
  - **On failure:** Follow Case A (test failure → pin below breaking version, restore lock, re-verify suite passes with pin, append entry + `git diff` transitive suspects to `docs/dep-update-issues-YYYY-MM-DD.md`, commit) or Case B (lock conflict → revert manifest floor, append entry, stage `docs/dep-update-issues-YYYY-MM-DD.md` only and commit `chore(deps): skip <package> update - <ecosystem> lock resolution conflict`). Ensure `docs/` exists before writing (create if absent).

  **`docs/dep-update-issues-YYYY-MM-DD.md` entry template** (create the file if absent; omit `Pinned to` for Case B and record `**Status:** floor reverted, no pin — package not installed at new version` + `uv lock --upgrade-package` or `npm lock/peer conflict` under `Which check failed`):

  ```markdown
  ## <package> <old_version> -> <new_version> — BLOCKED

  **Date:** YYYY-MM-DD
  **Branch:** feat/dep-update-YYYY-MM-DD
  **Pinned to:** `>=<old_version>,<<new_version>` (upper bound in manifest; omit for Case B)

  ### Which check failed
  <pytest / ruff / mypy / npm test / lock conflict command>

  ### Failing output (last 60 lines)
  ```
  <pasted failure output>
  ```

  ### Likely cause
  <1-2 sentence summary + transitive deps changed in `git diff uv.lock` or `git diff package-lock.json`>

  ### Resolution checklist
  - [ ] Review `<package>` changelog/release notes for `<old_version>..<new_version>`
  - [ ] Inspect `git diff uv.lock` / `git diff package-lock.json` for pulled transitive dependencies
  - [ ] Identify breaking change and update affected code/tests
  - [ ] Remove upper-bound pin, raise version floor, re-lock/sync, run full suite, commit
  ```

---

## Step 5 — Final report

Output the grouped summary (`Updated successfully`, `Pinned / blocked` with `docs/dep-update-issues-YYYY-MM-DD.md` path and any isolated CVE tickets created, `Already up to date`, and `Next steps` for `--no-ff` merge or `git revert`), then invoke the `post-run-review` skill against this run (if deployed).

## Guardrails

- Never force-push or merge to `main` without explicit user confirmation.
- Respect any protected paths declared in `dep-update.local.md`.
- Always commit the lockfile alongside the manifest in the same commit so `git revert` restores the exact prior environment.
