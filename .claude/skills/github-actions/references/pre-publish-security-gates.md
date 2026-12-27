# Pre-Publish CI Security Gates (SaaS Reference Pattern)

Battle-tested 3-gate GitHub Actions CI security pattern for containerized web/SaaS repositories. Layer these jobs onto your CI pipeline so dependency advisories, leaked secrets, non-permissive dependency licenses, container OS CVEs, dead image digests, missing HTTP security headers, and broken fail-closed boot checks are caught before merge.

All actions and container scanners below use immutable commit-SHA or digest pins (`@<40-char-sha> # vX.Y.Z` or `@sha256:...`) and keep tool/path references harness-neutral.

---

## Gate 1 — Advisory Dependency Audit + Full-History Secret Scan (`gitleaks`) + Zero-Dependency License Gate (`scan` job)

Runs on `push` (to `main`), `pull_request`, and a weekly `schedule` cron (`0 6 * * 1`) so newly disclosed CVEs in already-shipped dependencies surface even during quiet weeks without re-running lint/typecheck/tests on unchanged code (`if: github.event_name != 'schedule'` on build/test jobs).

### Workflow job (`scan`)

```yaml
on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  schedule:
    # Weekly scan catches newly disclosed CVEs on low-commit weeks.
    # Note: GitHub disables scheduled workflows after 60 days of repo inactivity.
    - cron: "0 6 * * 1"

jobs:
  scan:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4
        with:
          fetch-depth: 0 # full history so gitleaks inspects past commits too

      - uses: actions/setup-node@49933ea5288caeca8642d1e84afbd3f7d6820020 # v4
        with:
          node-version-file: ".nvmrc"
          cache: "npm"

      - run: npm ci

      - name: Dependency scan (advisory)
        # Advisory-only per security/dependency-hygiene.md: findings print on
        # every run without failing unrelated PRs; remediate via isolated bumps.
        continue-on-error: true
        run: npm audit --audit-level=high
        # Python projects: use `uv run pip-audit` (when uv.lock exists) or
        # `pip-audit --no-deps --disable-pip --skip-editable -r requirements.txt`
        # with `continue-on-error: true`.

      - name: Secret scan (full git history)
        # Git-history-aware (no --no-git) so only tracked history is scanned.
        # Set safe.directory=/repo because the container runs as root against
        # the runner's non-root checkout UID.
        run: |
          docker run --rm -v "${{ github.workspace }}:/repo" \
            -e GIT_CONFIG_COUNT=1 \
            -e GIT_CONFIG_KEY_0=safe.directory \
            -e GIT_CONFIG_VALUE_0=/repo \
            zricethezav/gitleaks:v8.30.1@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f \
            detect --source /repo -v --redact --config /repo/.github/gitleaks.toml

      - name: License allowlist gate
        run: node scripts/check-licenses.mjs
```

### Starter `.github/gitleaks.toml`

Extends the default ruleset (`useDefault = true`) rather than replacing it, carving out only harness documentation directories (`.agents`, `.claude`, `.dsh`) that legitimately carry example bearer/API tokens in skill docs:

```toml
# Extends the default gitleaks ruleset (never replaces stock rules).
title = "Project gitleaks config (extends default ruleset)"

[extend]
useDefault = true

[allowlist]
description = "Harness documentation directories with example tokens, not app code"
paths = [
  '''\.(agents|claude|dsh)/''',
]
```

### Zero-dependency `scripts/check-licenses.mjs`

A supply-chain license gate should not introduce its own third-party dependency tree. This script walks installed package roots in `node_modules` (top-level entries, `@scope/pkg`, and nested `node_modules` — ignoring vendored `package.json` manifests inside `dist` bundles), evaluates SPDX `OR` / `AND` expressions against an explicit permissive allowlist plus `name@version`-keyed `REVIEWED_OK` exemptions, and fails closed on GPL/AGPL/unknown licenses:

```javascript
#! /usr/bin/env node
// Zero-dependency license allowlist gate for CI's `scan` job.
// Fails closed on non-permissive, missing, or unreviewed licenses.
//
// Usage:
//   node scripts/check-licenses.mjs [rootDir]    (default: cwd)

import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ALLOWED = new Set([
  "MIT",
  "ISC",
  "0BSD",
  "BSD-2-Clause",
  "BSD-3-Clause",
  "Apache-2.0",
  "MPL-2.0",
  "Unlicense",
  "CC0-1.0",
  "CC-BY-4.0",
  "BlueOak-1.0.0",
  "MIT-0",
  "OFL-1.1",
  // Weak copyleft — accept only after reviewing SaaS/distribution obligations:
  // "EPL-2.0",
  // "LGPL-3.0-or-later",
]);

// Keyed `name@version` so any version bump re-triggers manual review.
const REVIEWED_OK = {
  // "argparse@2.0.1": 'field says "Python-2.0"; PSF permissive terms',
  // "url-template@2.0.8": 'field says "BSD"; LICENSE file is BSD-3-Clause',
  // "seq-queue@0.0.5": "no field; LICENSE file is MIT",
};

const root = process.argv[2] ?? process.cwd();
const nm = join(root, "node_modules");

if (!existsSync(nm)) {
  console.error(`License gate FAILED: no node_modules under ${root} (run npm ci first?)`);
  process.exit(1);
}

function licenseOk(expr) {
  const trimmed = expr.trim();
  if (Object.hasOwn(REVIEWED_OK, trimmed)) return true;
  const flat = trimmed.replace(/^\(+/, "").replace(/\)+$/, "");
  const orParts = flat.split(/\s+OR\s+/);
  if (orParts.length > 1) return orParts.some(licenseOk);
  const andParts = flat.split(/\s+AND\s+/);
  if (andParts.length > 1) return andParts.every(licenseOk);
  return ALLOWED.has(flat);
}

// Yields installed package roots only (skips vendored dist manifests).
function* packageRoots(base) {
  for (const entry of readdirSync(base, { withFileTypes: true })) {
    if (!entry.isDirectory() || entry.name.startsWith(".")) continue;
    const full = join(base, entry.name);
    if (entry.name.startsWith("@")) {
      for (const inner of readdirSync(full, { withFileTypes: true })) {
        if (!inner.isDirectory() || inner.name.startsWith(".")) continue;
        const scoped = join(full, inner.name);
        yield scoped;
        yield* underPackage(scoped);
      }
    } else {
      yield full;
      yield* underPackage(full);
    }
  }
}

function* underPackage(pkgDir) {
  const nested = join(pkgDir, "node_modules");
  if (existsSync(nested)) yield* packageRoots(nested);
}

const violations = [];
let checked = 0;

for (const pkgDir of packageRoots(nm)) {
  const manifest = join(pkgDir, "package.json");
  if (!existsSync(manifest)) continue;
  let pkg;
  try {
    pkg = JSON.parse(readFileSync(manifest, "utf-8"));
  } catch {
    violations.push(`${pkgDir}: unparseable package.json`);
    continue;
  }
  checked++;
  const id = `${pkg.name ?? pkgDir}@${pkg.version ?? "?"}`;
  if (Object.hasOwn(REVIEWED_OK, id)) continue;
  if (typeof pkg.license !== "string") {
    violations.push(`${id}: license field missing/not-a-string`);
    continue;
  }
  if (!licenseOk(pkg.license)) {
    violations.push(`${id}: license "${pkg.license}" not on allowlist`);
  }
}

if (violations.length > 0) {
  console.error(`License gate FAILED (${violations.length} violation(s)):`);
  for (const v of violations) console.error(`  - ${v}`);
  process.exit(1);
}
console.log(`License gate passed: ${checked} packages, all allowlisted`);
```

---

## Gate 2 — Two-Tier Container CVE Scan & Compose Digest Pull-Check (`image-scan` job)

`npm audit` / `pip-audit` never inspects the container's OS base image or compiled layers. Build the runtime image (and any separate migrations image) with `push: false, load: true` and scan in two tiers with SHA-pinned `aquasecurity/trivy-action`:

- **Tier 1 (BLOCKING):** `vuln-type: os`, `severity: HIGH,CRITICAL`, `ignore-unfixed: true`, `exit-code: "1"` (base-image rebases are cheap and safe).
- **Tier 2 (ADVISORY):** `vuln-type: library`, `severity: HIGH,CRITICAL`, `ignore-unfixed: true` (no `exit-code: "1"`, per `security/dependency-hygiene.md`).
- **Compose digest pull-check:** verify every `@sha256:` third-party image reference in `docker-compose*.yml` still resolves in its registry using `docker buildx imagetools inspect` (not `docker manifest inspect`, which false-rejects valid per-platform digests). Extract `refs` in the main shell with `set -o pipefail` (never `done < <(...)` process substitution, whose exit status bash silently drops).

```yaml
  image-scan:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4
      - uses: docker/setup-buildx-action@8d2750c68a42422c14e847fe6c8ac0403b4cbd6f # v3

      - name: Build app runtime image for scanning
        uses: docker/build-push-action@10e90e3645eae34f1e60eeb005ba3a3d33f178e8 # v6
        with:
          context: .
          push: false
          load: true
          tags: app:scan
          cache-from: type=gha
          cache-to: type=gha,mode=max

      # Optional: if your Dockerfile defines a separate `migrations` target,
      # build (`target: migrations`, `tags: app-migrations:scan`) and scan it
      # with the same two tiers below because it runs with DB credentials.

      # Note: 57a97c7e7821a5776cebc9bb87c984fa69cba8f1 is v0.35.0's commit SHA
      # (avoid annotated-tag object SHAs that break action digest-pinning).
      - name: Trivy CVE scan, OS packages (BLOCKING)
        uses: aquasecurity/trivy-action@57a97c7e7821a5776cebc9bb87c984fa69cba8f1 # v0.35.0
        with:
          image-ref: app:scan
          format: table
          exit-code: "1"
          ignore-unfixed: true
          vuln-type: os
          severity: HIGH,CRITICAL

      - name: Trivy CVE scan, library packages (ADVISORY)
        uses: aquasecurity/trivy-action@57a97c7e7821a5776cebc9bb87c984fa69cba8f1 # v0.35.0
        with:
          image-ref: app:scan
          format: table
          ignore-unfixed: true
          vuln-type: library
          severity: HIGH,CRITICAL

      - name: Pull-check pinned third-party images in docker-compose*.yml
        run: |
          set -o pipefail
          shopt -s nullglob
          compose_files=(docker-compose*.yml)
          [ ${#compose_files[@]} -gt 0 ] || {
            echo "pull-check: no docker-compose*.yml files found"
            exit 1
          }
          refs="$(grep -hE '^\s+image:' "${compose_files[@]}" | sed 's/.*image:[[:space:]]*//; s/"//g' | grep -F '@sha256:')" || {
            echo "pull-check: extraction failed (no @sha256: refs in ${compose_files[*]})"
            exit 1
          }
          [ -n "$refs" ] || { echo "pull-check: no pinned refs found"; exit 1; }
          failed=0
          while IFS= read -r ref; do
            echo "pull-check: $ref"
            if ! docker buildx imagetools inspect "$ref" > /dev/null 2>&1; then
              echo "UNPULLABLE: $ref"
              failed=1
            fi
          done <<< "$refs"
          exit "$failed"
```

---

## Gate 3 — Live Container Byte-Exact HTTP Security Header Smoke Test & Fail-Closed Boot Gate (`docker` job)

Security headers configured in framework config (e.g. `next.config.ts`) and boot-time fail-closed environment checks are invisible to unit tests and linters. Run the built runtime container against a real service database, probe both `/` and `/api/health`, assert all 7 `$`-anchored headers, verify `X-Powered-By:` is absent without vacuous `grep -qvi`, and prove missing required env vars exit `1` within 60 seconds:

```yaml
  docker:
    if: github.event_name != 'schedule'
    runs-on: ubuntu-latest
    needs: [scan, image-scan]
    timeout-minutes: 20
    services:
      db:
        image: postgres:16.15@sha256:cac8243312724d445e81848fef5614bccfaebee4bd53c99033378cb478db8d99
        env:
          POSTGRES_USER: postgres
          POSTGRES_PASSWORD: ci-placeholder000000000000000000
          POSTGRES_DB: appdb
        ports:
          - 5432:5432
        options: >-
          --health-cmd "pg_isready -U postgres -d appdb"
          --health-interval 5s
          --health-timeout 5s
          --health-retries 5
    steps:
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4
      - uses: docker/setup-buildx-action@8d2750c68a42422c14e847fe6c8ac0403b4cbd6f # v3

      - name: Build runtime image
        uses: docker/build-push-action@10e90e3645eae34f1e60eeb005ba3a3d33f178e8 # v6
        with:
          context: .
          push: false
          load: true
          tags: app:ci
          cache-from: type=gha
          cache-to: type=gha,mode=max

      - name: Run migrations and start smoke container
        run: |
          # Apply schema migrations against localhost:5432 before starting the container.
          docker run -d --name app-smoke -p 3000:3000 \
            --add-host=host.docker.internal:host-gateway \
            -e DATABASE_URL="postgresql://postgres:ci-placeholder000000000000000000@host.docker.internal:5432/appdb" \
            -e AUTH_SECRET="ci0000000000000000000000000000000" \
            -e APP_URL="http://localhost:3000" \
            app:ci
          for i in $(seq 1 15); do
            if curl -fsS http://127.0.0.1:3000/api/health; then
              exit 0
            fi
            sleep 2
          done
          echo "Health check never succeeded"
          docker logs app-smoke
          exit 1

      - name: Smoke test byte-exact HTTP security headers
        run: |
          # pipefail ensures curl failures aren't masked by `tr -d '\r'`.
          # Use <<< herestrings instead of `echo | grep -q` to avoid SIGPIPE (141) under pipefail.
          # Strip '\r' because `curl -I` emits CRLF and GNU grep on Linux treats '\r' as part of the line
          # (which can pass under Windows git-bash while failing on ubuntu-latest).
          set -o pipefail

          assert_security_headers() {
            local label="$1" headers="$2"
            grep -qi '^X-Content-Type-Options: nosniff$' <<< "$headers" || { echo "$headers"; echo "[$label] X-Content-Type-Options"; exit 1; }
            grep -qi '^X-Frame-Options: DENY$' <<< "$headers" || { echo "$headers"; echo "[$label] X-Frame-Options"; exit 1; }
            grep -qi "^Content-Security-Policy: frame-ancestors 'none'\$" <<< "$headers" || { echo "$headers"; echo "[$label] Content-Security-Policy"; exit 1; }
            grep -qi '^Referrer-Policy: strict-origin-when-cross-origin$' <<< "$headers" || { echo "$headers"; echo "[$label] Referrer-Policy"; exit 1; }
            grep -qi '^Strict-Transport-Security: max-age=300$' <<< "$headers" || { echo "$headers"; echo "[$label] Strict-Transport-Security"; exit 1; } # pre-domain / staging example; raise to max-age=31536000; includeSubDomains once HTTPS is permanent
            grep -qi '^Permissions-Policy: camera=(), microphone=(), geolocation=(), browsing-topics=()$' <<< "$headers" || { echo "$headers"; echo "[$label] Permissions-Policy"; exit 1; }
            grep -qi '^X-DNS-Prefetch-Control: off$' <<< "$headers" || { echo "$headers"; echo "[$label] X-DNS-Prefetch-Control"; exit 1; }
            # Never use `grep -qvi` for absence checks: -v matches any non-matching line (vacuously true on HTTP status line).
            if grep -qi '^X-Powered-By:' <<< "$headers"; then
              echo "$headers"
              echo "[$label] X-Powered-By present"
              exit 1
            fi
          }

          headers=$(curl -fsSI http://127.0.0.1:3000/ | tr -d '\r') || { docker logs app-smoke; exit 1; }
          assert_security_headers "/" "$headers"

          api_status=$(curl -sS -o /dev/null -w '%{http_code}' http://127.0.0.1:3000/api/health) || { docker logs app-smoke; exit 1; }
          echo "/api/health status: $api_status"
          api_headers=$(curl -sSI http://127.0.0.1:3000/api/health | tr -d '\r') || { docker logs app-smoke; exit 1; }
          assert_security_headers "/api/health" "$api_headers"

      - name: Stop smoke container
        if: always()
        run: docker rm -f app-smoke || true

      - name: Boot-time fail-closed gate crashes on missing env
        run: |
          set +e
          output=$(timeout 60 docker run --rm --name app-missing-env \
            -e AUTH_SECRET="ci0000000000000000000000000000000" \
            -e APP_URL="https://ci-smoke.example.com" \
            app:ci 2>&1)
          exit_code=$?
          set -e
          echo "$output"
          if [ "$exit_code" -ne 1 ]; then
            echo "Expected exit code 1 for missing required database env, got $exit_code"
            exit 1
          fi
          if ! grep -q "Missing required environment variable: POSTGRES_PASSWORD" <<< "$output"; then # adapt to your app's fail-closed boot-error message
            echo "Container exited 1, but not for the expected fail-closed env guard"
            exit 1
          fi
```
