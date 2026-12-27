# Node / npm Dependency Update Mechanics

Ecosystem reference for `dep-update` when managing JavaScript/TypeScript projects with `package.json` and `package-lock.json`.

## 1. Outdated & Vulnerability Discovery

1. Check outdated direct dependencies:
   ```powershell
   npm outdated --json
   ```
   *(Note: `npm outdated` exits `1` when outdated packages exist; parse stdout JSON rather than treating exit `1` as a crash.)*
2. Check for known CVEs:
   ```powershell
   npm audit --json
   ```
   Map every direct or reachable CVE package to **Tier 1 (Security)** and enforce the **CVE Isolation Rule** in `SKILL.md` (one isolated CVE commit per fix, or an isolated CVE ticket if breaking/unfixable).
3. Read `package.json` (`dependencies`, `devDependencies`, `optionalDependencies`) and filter to direct dependencies (matching `npm outdated` entries where `current !== latest`).

## 2. Manifest Bump & Lock Update (`4a`–`4b`)

### 4a. Update version range in `package.json`
- Raise the dependency range floor to the target version (preserving existing range prefix style `^` / `~` / exact, or tightening as configured in `dep-update.local.md`):
  - `"zod": "^3.23.0"` → `"zod": "^3.24.2"`
- Preserve formatting and unrelated keys.

### 4b. Safe lockfile update (scripts disabled during inspection)
Update the lockfile and install with lifecycle scripts disabled first so untrusted install hooks cannot execute before inspection:
```powershell
npm install <package>@<new_version> --package-lock-only
npm ci --ignore-scripts
```
- **Lock/peer-dependency conflict:** Do **not** run tests. Revert `package.json` to the prior version, log `"npm lock/peer conflict"` in `docs/dep-update-issues-YYYY-MM-DD.md`, and stage only the plan file.

## 3. Node Supply-Chain IOC & Lifecycle Script Diff Check (`4c`)

**Mandatory before enabling scripts, running tests, or committing:**

1. **Inspect `git diff package-lock.json`:**
   - **Registry & tarball provenance:** Confirm `resolved` URLs point to the expected registry (e.g., `https://registry.npmjs.org/...`), integrity hashes (`sha512-...`) are present, and no unexpected `git+https://`, tarball URL, or non-registry source appeared.
   - **Lifecycle script additions:** Search the `package-lock.json` diff for newly added `"hasInstallScript": true` flags across both the target package and newly pulled transitive dependencies.
2. **Inspect `"scripts"` (`preinstall`, `install`, `postinstall`, `prepare`) and `"bin"` directly inside `node_modules/<pkg>/package.json` (and inside any newly added transitive package flagged with `"hasInstallScript": true` in `package-lock.json`):**
   - Red flags requiring immediate **STOP + user escalation**:
     - Newly added `preinstall`/`install`/`postinstall` invoking `curl`, `wget`, `Invoke-WebRequest`, `node -e`, `powershell`, `bash -c`, obfuscated/base64 payloads, or accessing `.env`/`~/.ssh`/`~/.npmrc`.
     - Known malicious package names or typosquats.
3. Only if the diff is clean and a package legitimately requires native build scripts (documented or user-approved), run `npm rebuild <package>` or `npm ci` before testing.

## 4. Verification Suite Auto-Detection (`4d`)

Detect available scripts in `package.json` (or override via `dep-update.local.md`), running in order and stopping at the first failure (capturing exit code + last 60 lines):

1. **Format / Lint:** `npm run format:check` (if present), `npm run lint` (if present).
2. **Typecheck:** `npm run typecheck` (or `npx tsc --noEmit` if `tsconfig.json` exists and no script is defined).
3. **Tests:** `npm test` (or `npm run test:unit` / `vitest run` as defined in `package.json`).
4. **Build (if present):** `npm run build`.

## 5. Commit & Failure Pinning (`4e`)

- **On success:** Stage `package.json` and `package-lock.json` (plus any formatter-updated files if applicable).
  - Non-CVE update commit: `chore(deps): update <package> <old_version> -> <new_version>`
  - Security CVE update commit (always isolated): `fix(deps): update <package> <old_version> -> <new_version> (<CVE-ID>)`
- **On test failure (Case A):**
  1. Restore `package-lock.json` from `HEAD` first (`git checkout -- package-lock.json`) so the candidate bump and transitive resolutions are cleanly discarded.
  2. Tighten `package.json` to the prior known-good version/upper-bound (e.g., `"<old_version>"` or `">=<old_version> <<new_version>"`), re-generate lock if needed (`npm install --package-lock-only`), and install cleanly with `npm ci --ignore-scripts`.
  3. Re-run the verification suite to confirm the pinned state passes. If it still fails, stop immediately and leave uncommitted changes for inspection.
  4. Append the failure entry (last 60 lines + transitive `git diff package-lock.json` suspects) to `docs/dep-update-issues-YYYY-MM-DD.md`.
  5. Stage `package.json`, `package-lock.json`, and `docs/dep-update-issues-YYYY-MM-DD.md` and commit (`chore(deps): pin <package> <old_version> - <new_version> breaks tests`). If the failed update blocks a CVE fix, create an isolated CVE ticket in the project tracker.
