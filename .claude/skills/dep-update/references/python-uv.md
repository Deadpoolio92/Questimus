# Python (`uv`) Dependency Update Mechanics

Ecosystem reference for `dep-update` when managing Python projects with `pyproject.toml` and `uv.lock`.

## 1. Outdated & Vulnerability Discovery

1. Check outdated packages in the active environment:
   ```powershell
   uv pip list --outdated --format=columns
   ```
   *(POSIX: identical command. Fallback if checking a non-uv-managed env without `uv pip`: `uv run pip list --outdated --format=columns`.)*
2. Check for known CVEs (if `pip-audit` is available):
   ```powershell
   uv run pip-audit --format json
   ```
   Any package with a reported CVE goes into **Tier 1 (Security)** and follows the **CVE Isolation Rule** in `SKILL.md`.
3. Open `pyproject.toml` and extract direct dependency names from `[project.dependencies]`, `[project.optional-dependencies]` (e.g. `dev`), and `[dependency-groups]` (PEP 735, e.g. `dev`).
4. Normalize names on both sides before matching: lowercase and treat `-` and `_` as equivalent (`PyYAML` → `pyyaml`, `pytest_asyncio` → `pytest-asyncio`). Discard transitive dependencies not declared directly in `pyproject.toml`.

## 2. Manifest Bump & Lock Update (`4a`–`4b`)

### 4a. Raise the floor in `pyproject.toml`
- Locate the dependency entry in `pyproject.toml` and raise the lower bound to the target version, preserving inline comments:
  - `"fastapi>=0.116"` → `"fastapi>=0.136.3"`
  - `"cryptography>=44.0"` → `"cryptography>=48.0.0"`
- If an existing upper bound is now below the new floor, remove the stale upper bound:
  - `"weasyprint>=65,<69"` → `"weasyprint>=69.0"`

### 4b. Upgrade lock & sync
```powershell
uv lock --upgrade-package <package-name>
if ($?) { uv sync }
```
*(POSIX: `uv lock --upgrade-package <package-name> && uv sync`)*

- **Lock conflict (non-zero `uv lock`):** Do **not** run the test suite. Revert `pyproject.toml` to the prior floor (no upper-bound pin needed since the new version was never installed), record `"uv lock --upgrade-package"` as the failing check in `docs/dep-update-issues-YYYY-MM-DD.md`, and stage only the plan file.

## 3. Python Supply-Chain IOC & Build-Hook Diff Check (`4c`)

Before running tests or committing, inspect `git diff uv.lock`:
- **Tarball/registry provenance:** Verify `source` and `sdist`/`wheels` URLs come from trusted registries (PyPI `files.pythonhosted.org` or configured private index). Flag any unexpected external URL, git rev, or missing hash.
- **sdist vs wheel shift:** Flag if a package previously resolved to a pure/binary wheel and now falls back to an `sdist` (source distributions execute `setup.py` / PEP 517 build backends at build/install time).
- **Build-hook / binary anomalies:** Inspect any newly introduced native binaries or build-backend changes in `uv.lock`, and watch test/import output for native wheel regressions (C-extension load errors, SQLCipher/crypto/system library binding failures).

## 4. Verification Suite Auto-Detection (`4d`)

Do **not** hardcode `mypy src/`. Detect the project's actual checks from `pyproject.toml`, `dep-update.local.md`, or directory layout (stopping at the first failure and capturing the exit code + last 60 lines):

1. **Formatter / Linter:** If `ruff` is configured in `pyproject.toml` or `.ruff.toml`:
   - `uv run ruff format .` (or `--check` if project policy forbids auto-reformat during dep updates)
   - `uv run ruff check .`
2. **Typechecker:** Detect target paths rather than assuming `src/`:
   - Check `[tool.mypy]` `files` in `pyproject.toml` or `mypy.ini`; otherwise use `src/` if present, `app/` if present, or `.`.
   - `uv run mypy <detected-target>` (or `uv run pyright` if the project uses Pyright).
3. **Tests:**
   - `uv run pytest` (unless `dep-update.local.md` specifies additional flags or test commands).

## 5. Commit & Failure Pinning (`4e`)

- **On success:** Stage `pyproject.toml`, `uv.lock`, and any formatter-touched tracked files (`git add pyproject.toml uv.lock && git add -u`).
  - Non-CVE update commit: `chore(deps): update <package> <old_version> -> <new_version>`
  - Security CVE update commit (always isolated): `fix(deps): update <package> <old_version> -> <new_version> (<CVE-ID>)`
- **On test failure (Case A):**
  1. Revert the floor in `pyproject.toml` and add an exclusive upper bound below the breaking version with a comment pointing to the fix plan:
     ```toml
     "<package>>=<old_version>,<<new_version>"  # <new_version> breaks tests — see docs/dep-update-issues-YYYY-MM-DD.md
     ```
  2. Restore lock & env: `uv lock` then `uv sync`.
  3. Re-run the full verification suite to confirm the pin passes. If it still fails, stop immediately and leave the uncommitted pinned state for the user to inspect.
  4. Append the package entry + 60-line failure log + `git diff uv.lock` transitive-change analysis to `docs/dep-update-issues-YYYY-MM-DD.md`.
  5. Stage `pyproject.toml`, `uv.lock`, and `docs/dep-update-issues-YYYY-MM-DD.md` and commit (`chore(deps): pin <package> <old_version> - <new_version> breaks tests`). If the failed package had an active CVE, also create an isolated CVE ticket in the project tracker.
