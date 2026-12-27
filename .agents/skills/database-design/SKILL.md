---
name: database-design
description: Production database design, platform selection, schema modeling, migration patterns, and deep Postgres performance optimization rules.
allowed-tools: [Read, Write, Edit, Glob, Grep, Bash, AskUserQuestion]
harness: universal
---

# Database Design

Single entry point and orchestrator for production database engineering — from initial engine and ORM selection through relational modeling, zero-downtime migrations, NoSQL document design, and deep PostgreSQL engine optimization. Operates across 5 specialized operational modes via progressive disclosure.

---

## Core Mandate: Think Before Modeling

- **Ask context first**: Never default to PostgreSQL/Prisma without evaluating deployment constraints, concurrency, and access patterns.
- **Model the domain**: UI views change rapidly; real-world domain entities and relational invariants endure.
- **Safety by default**: Enforce integrity via database constraints and execute schema changes via reversible expand/contract migrations.

---

## Operational Modes & Routing

Dispatch immediately to the specialized reference matching user intent:

| Mode | Trigger Phrases | Authoritative Reference |
|:---|:---|:---|
| **1. Platform & ORM Selection** | "which database", "which ORM", "database selection", "Postgres vs SQLite", "Prisma vs Drizzle", "serverless db" | [`references/platform-selection.md`](references/platform-selection.md) |
| **2. Schema Modeling & Integrity** | "design schema", "create tables", "normalize table", "primary key strategy", "data types", "foreign keys", "add indexes" | [`references/schema-design.md`](references/schema-design.md) (Checklist: [`references/schema-design-checklist.md`](references/schema-design-checklist.md)) |
| **3. Migrations & Zero-Downtime Evolution** | "database migration", "schema migration", "zero-downtime", "expand contract", "add column safely", "migration rollback" | [`references/migrations.md`](references/migrations.md) (Template: [`assets/templates/migration-template.sql`](assets/templates/migration-template.sql)) |
| **4. NoSQL / Document Modeling** | "design NoSQL schema", "MongoDB schema", "embed vs reference", "document design", "MongoDB index" | [`references/nosql-design.md`](references/nosql-design.md) |
| **5. Postgres Engine Optimization** | "Postgres performance", "slow Postgres query", "EXPLAIN ANALYZE", "connection pooling", "Postgres locking", "RLS performance" | [`references/postgres/`](references/postgres/AGENTS.md) (36 rules in [`references/postgres/`](references/postgres/)) |

---

## Tooling & Validation Helpers

- **Automated Schema Validator**: Run `python scripts/schema_validator.py <project_path>` to audit schemas (Prisma-aware; flags missing primary keys, unindexed foreign keys, and missing audit timestamps).
- **Migration SQL Template**: Use [`assets/templates/migration-template.sql`](assets/templates/migration-template.sql) as the base skeleton for reversible DDL scripts.
- **Design Verification Checklist**: Complete the pre- and post-design checklist in [`references/schema-design-checklist.md`](references/schema-design-checklist.md) prior to production sign-off.

---

## Cross-Domain Coordination

- **Neon Serverless Branching**: For Neon-specific connection pooling, autoscaling, and preview branch workflows, consult `neon-postgres`.
- **Prisma In-Depth**: For deep Prisma schema modeling, client generation, and studio patterns, consult `prisma-expert`.
- **Backend Architecture**: For macro service boundaries, Clean Architecture, and domain aggregates, consult `backend-architecture-guidance`.
- **Deep Postgres Engine Tuning**: All 36 Supabase performance rules across 8 categories reside in [`references/postgres/`](references/postgres/).
