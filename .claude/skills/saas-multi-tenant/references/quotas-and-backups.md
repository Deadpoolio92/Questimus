# Multi-Tenant Quotas & Tenant-Scoped Backups

Implementation patterns for atomic quota/entitlement enforcement and safe tenant-scoped backup/restore pipelines.

---

## 1. Atomic DB-Level AI / Usage Quota Enforcement

### Anti-Pattern: Non-Atomic `check` + `record`
Calling `checkAiCap(accountId)` (read count `< cap`) and later `recordAiGeneration(accountId)` (insert usage row) without a shared lock or transaction is **non-atomic**: `N` concurrent requests all observe `used = cap - 1`, pass the check simultaneously, and overshoot the cap by up to `N - 1`.

### Safe Atomic Patterns (pick one)

1. **Atomic conditional increment (preferred for counters):**
   The conditional `UPDATE` assumes the period row already exists; ensure row existence first with an idempotent `INSERT ... ON CONFLICT DO NOTHING` (or combine into a single atomic `INSERT ... ON CONFLICT DO UPDATE ... WHERE`):
   ```sql
   INSERT INTO tenant_quotas (tenant_id, period_start, used, cap)
   VALUES ($1, $2, 0, $3)
   ON CONFLICT (tenant_id, period_start) DO NOTHING;

   UPDATE tenant_quotas
   SET used = used + 1, updated_at = NOW()
   WHERE tenant_id = $1
     AND period_start = $2
     AND used < cap
   RETURNING used, cap;
   ```
   *(Single-statement variant: `INSERT INTO tenant_quotas (tenant_id, period_start, used, cap) VALUES ($1, $2, 1, $3) ON CONFLICT (tenant_id, period_start) DO UPDATE SET used = tenant_quotas.used + 1, updated_at = NOW() WHERE tenant_quotas.used < tenant_quotas.cap RETURNING used, cap;` — requires `cap >= 1`.)*
   Zero rows returned → deny (`429` / `cap-exceeded`) before calling the LLM or paid API.
2. **`SERIALIZABLE` transaction (when usage is derived from append-only audit rows):**
   Wrap the count query and usage insert in `SERIALIZABLE` isolation (`SET TRANSACTION ISOLATION LEVEL SERIALIZABLE`), retrying bounded serialization failures (`40001`).
3. **Fail closed on read/counter failure:** A broken tier or counter read must return `cap-read-failure` (block the request + emit structured error log with `errorType`/`errorCode`), **never** fail open to unlimited free generations.

### Period Windowing & Entitlement Precedence

- **Timezone-aware calendar months (when billing/UI promises local midnight reset):** Do not derive month bounds from `new Date()` in container-local UTC if customers expect `Europe/Vienna` (or tenant-local) midnight resets. Compute wall-clock month boundaries with `Intl.DateTimeFormat(..., { timeZone })` in a two-pass DST-safe midnight conversion (`zonedMidnightToInstant`) to produce exact UTC `gte`/`lt` bounds.
- **Cover-now fallback for stored subscription periods (`entitlement.ts`):** Prefer the active subscription's stored `[periodStart, periodEnd)` *only while* `periodEnd > now`. If a stored pair has lapsed (missed renewal webhook), treat it as absent and fall back to the computed UTC cadence window (`[1st 00:00, next 1st 00:00)` for monthly, epoch-aligned 14/7-day windows for biweekly/weekly) so a tenant never gets frozen inside an expired window.

---

## 2. Tenant-Scoped Backup Export & Restore

Port these invariants from production backup engines (`snapshot.py`, `backup.ts`):

### Exclusions (Never Back Up Live/Secret State)
- **Temp & sandbox directories:** Exclude `.tmp/`, `.verify_sandbox/`, `.restore_sandbox/`.
- **Live DB journal/WAL siblings:** Exclude `*-wal`, `*-shm`, `*-journal`; capture the database via an online backup API (`sqlite3.Connection.backup` / `sqlcipher` independent connection / logical table dump) rather than copying raw live DB files.
- **Host-bound & secret tables:** Exclude `.env`/secrets, `ai_usage`, `analytics_events`, `audit_log`, `onboarding_sessions`, `user_accounts` (install-local identity joins), `account_entitlements`, `subscriptions`, and `payment_records` (legal-retention ledger that survives account deletion and re-syncs from provider).
- **Boot-time registry drift check:** Assert at startup that every database table is explicitly listed in either `TABLES` (backed up, must carry `tenantId`/`accountId`) or `EXCLUDED_TABLES` — fail startup if a new table is uncategorized.

### Minimal Cleartext Manifest & Scope Stamping
- **Minimal cleartext `manifest.json`:** Store only `{ format, version }` in cleartext zip metadata; keep row counts, export timestamps, and table payloads inside the encrypted `backup.bin` (`AES-256-GCM` + bounded `scrypt`) so the archive reveals no tenant data-volume profile.
- **Overwrite scope on restore:** In `toDbRow(table, raw, restoringAccountId)`, always stamp `accountId`/`tenantId` from the **authenticated restoring scope** — never trust tenant IDs embedded in the archive. Refuse restore inside a single rollback-safe transaction if target tenant tables are non-empty.
