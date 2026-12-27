# Migrations & Zero-Downtime Evolution

Engineering patterns, operational procedures, and rollback strategies for evolving production database schemas without downtime or data loss.

---

## Core Principles of Schema Evolution

1. **Every Migration Must Be Reversible**: Always write and test a corresponding `down` migration before deploying to staging or production.
2. **Backward Compatibility First**: Running applications must continue to function before, during, and after migration scripts execute.
3. **Decouple DDL from Data Backfills**: Separate structural schema alterations from long-running data transformation scripts.
4. **Never Lock Hot Tables in Long Transactions**: Multi-minute exclusive table locks trigger cascading connection exhaustion and application outages.

---

## Zero-Downtime Expand / Contract Pattern

The **Expand/Contract** (or Parallel Run) lifecycle ensures that continuous deployment pipelines never break running application pods during database migrations.

```text
Phase 1: EXPAND
┌────────────────────────────────────────────────────────┐
│ Add new nullable column or table.                      │
│ Old app version reads & writes old column.             │
│ Both old and new structures exist simultaneously.      │
└────────────────────────────────────────────────────────┘
                           │
                           ▼
Phase 2: BACKFILL
┌────────────────────────────────────────────────────────┐
│ Run throttled batch script to copy past historical data│
│ from old column to new column in small chunks.         │
└────────────────────────────────────────────────────────┘
                           │
                           ▼
Phase 3: DUAL-WRITE
┌────────────────────────────────────────────────────────┐
│ Deploy application version that writes to BOTH old and │
│ new structures, but still reads from the old structure.│
└────────────────────────────────────────────────────────┘
                           │
                           ▼
Phase 4: CUTOVER
┌────────────────────────────────────────────────────────┐
│ Deploy application version that reads & writes from    │
│ the NEW structure only. Legacy read path retired.      │
└────────────────────────────────────────────────────────┘
                           │
                           ▼
Phase 5: CONTRACT
┌────────────────────────────────────────────────────────┐
│ Verify zero traffic touches old column. Drop old column│
│ or table in a lightweight final migration.             │
└────────────────────────────────────────────────────────┘
```

---

## Safe Schema Evolution Recipes

### 1. Adding a Column Safely

```sql
-- ANTI-PATTERN (Downtime risk on massive tables in older engines):
-- ALTER TABLE users ADD COLUMN phone_number VARCHAR(20) NOT NULL DEFAULT 'unknown';
-- Causes full table rewrite and exclusive lock!

-- SAFE ZERO-DOWNTIME RECIPE:
-- Step 1 (Expand): Add column as nullable without table rewrite
ALTER TABLE users ADD COLUMN phone_number VARCHAR(20);

-- Step 2 (Backfill): Batch update existing records in small increments
-- UPDATE users SET phone_number = 'unknown' WHERE id BETWEEN 1 AND 10000 AND phone_number IS NULL;

-- Step 3 (Deploy app code writing to phone_number):

-- Step 4 (Lock-Safe NOT NULL constraint - PostgreSQL pattern):
ALTER TABLE users ADD CONSTRAINT check_phone_not_null CHECK (phone_number IS NOT NULL) NOT VALID;
ALTER TABLE users VALIDATE CONSTRAINT check_phone_not_null;
-- Validates constraint without holding an AccessExclusiveLock on the whole table!
```

### 2. Renaming a Column Safely

Direct `RENAME COLUMN` commands immediately break running application instances still expecting the old column name.

```sql
-- Step 1 (Expand): Add the new column
ALTER TABLE users ADD COLUMN email_address VARCHAR(255);

-- Step 2 (Dual-write via trigger or app code):
CREATE OR REPLACE FUNCTION sync_user_email() RETURNS TRIGGER AS $$
BEGIN
  NEW.email_address := NEW.email;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_sync_email BEFORE INSERT OR UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION sync_user_email();

-- Step 3 (Backfill past records):
UPDATE users SET email_address = email WHERE email_address IS NULL;

-- Step 4 (Deploy App V2): Reads and writes email_address only.

-- Step 5 (Contract): Remove trigger and drop obsolete column
DROP TRIGGER trg_sync_email ON users;
DROP FUNCTION sync_user_email();
ALTER TABLE users DROP COLUMN email;
```

### 3. Creating Indexes Without Locking Reads/Writes

Standard `CREATE INDEX` commands acquire a `SHARE` lock on the table, blocking all concurrent writes (`INSERT`, `UPDATE`, `DELETE`) until index construction completes.

```sql
-- PostgreSQL: Non-blocking concurrent index build
CREATE INDEX CONCURRENTLY idx_users_active_email ON users (email) WHERE is_active = true;

-- MySQL (InnoDB Online DDL):
ALTER TABLE users ADD INDEX idx_email (email), ALGORITHM=INPLACE, LOCK=NONE;
```

---

## ORM Migration Tooling

### Prisma

```bash
# Development: generates migration and applies locally
npx prisma migrate dev --name add_profile_fields

# Production deployment pipeline (strictly applies pending migrations):
npx prisma migrate deploy

# Introspect database state:
npx prisma db pull
```
*Note: For complex zero-downtime DDL (such as `CONCURRENTLY`), create an empty migration via `prisma migrate dev --create-only` and hand-craft the SQL.*

### Drizzle ORM

```bash
# Generate SQL migration files from drizzle schema:
npx drizzle-kit generate

# Execute migrations against target database:
npx drizzle-kit migrate

# Visual studio for inspecting records:
npx drizzle-kit studio
```

### TypeORM

```typescript
// migrations/1701234567890-AddPhoneToUsers.ts
import { MigrationInterface, QueryRunner, TableColumn } from "typeorm";

export class AddPhoneToUsers1701234567890 implements MigrationInterface {
  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.addColumn(
      "users",
      new TableColumn({
        name: "phone_number",
        type: "varchar",
        length: "20",
        isNullable: true,
      })
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.dropColumn("users", "phone_number");
  }
}
```
Execution: `npm run typeorm migration:run` | Rollback: `npm run typeorm migration:revert`

### Sequelize

```javascript
// migrations/20261016-add-phone-to-users.js
module.exports = {
  up: async (queryInterface, Sequelize) => {
    await queryInterface.addColumn('users', 'phone_number', {
      type: Sequelize.STRING(20),
      allowNull: true
    });
  },
  down: async (queryInterface) => {
    await queryInterface.removeColumn('users', 'phone_number');
  }
};
```
Execution: `npx sequelize-cli db:migrate` | Rollback: `npx sequelize-cli db:migrate:undo`

---

## Rollback Protocols & Disaster Recovery

1. **Transactional DDL**:
   - In **PostgreSQL**, DDL statements (like `CREATE TABLE`, `ALTER TABLE`, `ADD COLUMN`) are fully transactional. Wrap migrations in `BEGIN ... COMMIT` blocks so failures rollback completely.
   - *Exception*: Statements like `CREATE INDEX CONCURRENTLY` or `VACUUM` cannot run inside a transaction block.
   - In **MySQL**, DDL statements trigger an implicit commit and cannot be rolled back inside a transaction.
2. **Table Backup Pattern for Risky Transformations**:
   Before modifying table structures with irreversible row manipulations:
   ```sql
   CREATE TABLE customers_backup_20261016 AS SELECT * FROM customers;
   ```
   Drop the backup table only after application metrics confirm stability post-release.
3. **Rollback Rehearsal**:
   Never run a migration in production without verifying the `down` migration script on staging against realistic row counts.

---

## Common Pitfalls

| Pitfall | Root Cause | Prevention |
|:---|:---|:---|
| **Cascading Lock Exhaustion** | Adding a column with a volatile default expression (`DEFAULT clock_timestamp()`) rewrites entire table while holding exclusive lock. | Use constant defaults or add column as nullable and backfill separately. |
| **Deadlocks During DDL** | Migration script attempts `ALTER TABLE` while high-frequency read/write queries hold shared locks. | Set a short `lock_timeout` in the migration session (`SET lock_timeout = '2s';`). Retry if lock acquisition fails. |
| **Unbounded Backfills** | Running `UPDATE large_table SET ...` in one statement locks millions of rows and fills WAL logs. | Slice backfills into batches of 1,000–5,000 rows with pauses between iterations. |
| **Untested Down Scripts** | `down` scripts that fail because of lingering foreign keys or type constraints added during `up`. | Test both `up` and `down` cycles in CI pipelines. |

---

## Templates & Validation Helpers

- Reversible migration SQL starter template: [`assets/templates/migration-template.sql`](../assets/templates/migration-template.sql)
- Automated schema validation script: [`scripts/schema_validator.py`](../scripts/schema_validator.py)
- For Postgres engine safe evolution rules and locking diagnostics, see [`references/postgres/schema-safe-evolution.md`](postgres/schema-safe-evolution.md).
