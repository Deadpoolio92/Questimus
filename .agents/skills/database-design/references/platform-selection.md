# Platform & ORM Selection

Guidelines, decision trees, and trade-off analyses for selecting the optimal database engine and ORM / query builder for production workloads.

---

## Core Principle

> **Model the application context, not just generic patterns.**
> Never default to PostgreSQL + Prisma without evaluating deployment constraints, query complexity, latency requirements, edge/serverless runtimes, and scale.

---

## Database Selection

### Decision Tree

```text
What are your primary application requirements?
│
├── Full Relational Features (ACID, complex JOINs, foreign keys, window functions)
│   ├── Self-Hosted / Standard Containers
│   │   ├── General Enterprise / Extensibility → PostgreSQL
│   │   └── High-Concurrency Read/Write Web Tier → MySQL / MariaDB
│   └── Serverless / Auto-scaling
│       ├── Serverless Postgres with branching & scale-to-zero → Neon (see `neon-postgres`)
│       └── Full Backend-as-a-Service with Auth/Realtime/RLS → Supabase (see `references/postgres/`)
│
├── Edge Deployment / Ultra-Low Latency (<10ms globally)
│   └── Globally replicated embedded SQL → Turso (Edge SQLite via libSQL)
│
├── Embedded / CLI / Local / Single-Process
│   └── Zero-configuration, file-based SQL → SQLite
│
├── AI / Vector Embeddings & Similarity Search
│   ├── Hybrid Relational + Vector → PostgreSQL with pgvector (HNSW / IVFFlat)
│   └── Dedicated Scale → Specialized vector stores (Pinecone, Qdrant, Milvus)
│
├── Global Scale / Distributed Multi-Region SQL
│   ├── Scalable MySQL-compatible tier → PlanetScale
│   └── Distributed multi-master ACID → CockroachDB, YugabyteDB
│
└── Flexible / Semi-Structured / Document-Driven
    └── High write velocity, evolving schemas → MongoDB (see `references/nosql-design.md`)
```

### Database Comparison Matrix

| Database | Primary Architecture | Best For | Key Trade-offs | Scalability & Operations |
|:---|:---|:---|:---|:---|
| **PostgreSQL** | Monolithic relational (ACID) | Complex queries, analytics, JSONB, rich extensions (`pgvector`, `PostGIS`) | Requires connection pooling at scale; manual failover/sharding unless managed | Vertical scale; read replicas; deep engine optimization (see `references/postgres/`) |
| **Neon** | Serverless disaggregated Postgres | Modern serverless, preview environments, developer branching, scale-to-zero | Cold starts on paused branches; requires connection pooling for Lambdas | Compute autoscaling detached from storage; instant branching |
| **Supabase** | Managed Postgres + BaaS suite | Full-stack apps, Auth, Realtime, Row-Level Security (RLS), auto-generated APIs | Vendor coupling if using proprietary client libraries; RLS performance overhead | Managed horizontal/vertical scaling; connection pooling via Supavisor |
| **Turso** | Distributed libSQL (SQLite fork) | Edge computing (Cloudflare Workers, Vercel Edge), micro-databases, multi-tenant silos | Single-writer per database location; SQLite feature limitations (no stored procs) | Ultra-fast read replicas deployed close to users; instant creation |
| **SQLite** | In-process file/memory SQL | Mobile apps, CLI tools, embedded devices, local development, read-heavy web apps | Single-writer concurrency lock; no network layer; limited ALTER TABLE capabilities | Bounded by single disk/node capacity |
| **MySQL / MariaDB** | Relational SQL engine | Read-heavy web applications, standard CMS/e-commerce, high-throughput replication | Less sophisticated extension ecosystem and JSON operators compared to Postgres | Mature clustering, binlog replication, Galera cluster |
| **PlanetScale** | Distributed MySQL (Vitess engine) | Massive scale, horizontal sharding, zero-downtime schema migrations | No foreign key constraints enforced at DB level; distributed JOIN penalties | Automatic horizontal sharding; non-blocking schema branches |
| **CockroachDB** | Distributed Spanner-like SQL | Globally distributed multi-region applications requiring strict serializable ACID | Higher baseline latency for local operations; resource-intensive cluster nodes | Multi-region survivability; horizontal partition rebalancing |
| **MongoDB** | Document store (BSON) | Dynamic schemas, catalogs, rapid prototyping, denormalized documents | Joins (`$lookup`) are expensive; memory-heavy; transactions incur overhead | Horizontal sharding via mongos; replica sets |

---

## ORM & Query Builder Selection

### Decision Tree

```text
What is the development runtime and architecture context?
│
├── TypeScript / JavaScript
│   ├── Edge Runtimes (Cloudflare Workers, Vercel Edge, Bun)
│   │   └── Minimal bundle size, SQL-like syntax, zero-overhead → Drizzle ORM
│   ├── Schema-First Developer Experience (Full Node.js backend)
│   │   └── Declarative schema, Prisma Studio, type-safe client → Prisma (see `prisma-expert`)
│   ├── Type-Safe SQL Query Builder (Zero runtime baggage)
│   │   └── Full SQL dialect power, compile-time type safety → Kysely
│   ├── Enterprise / NestJS / Active Record
│   │   └── Decorator-driven class entities, repository pattern → TypeORM
│   └── Legacy Node.js
│       └── Classic Active Record → Sequelize
│
├── Python Ecosystem
│   ├── Modern Async / Enterprise SQL → SQLAlchemy 2.0 (Core + ORM)
│   └── FastAPI-native Pydantic integration → SQLModel
│
└── Maximum Control / Heavy Analytics
    └── Hand-tuned SQL queries with parameter binding → Raw SQL / `slonik` / `pg`
```

### ORM Trade-off Analysis

| Tool | Ecosystem | Model Style | Edge / Serverless Ready | Key Strengths | Known Trade-offs |
|:---|:---|:---|:---|:---|:---|
| **Drizzle** | TypeScript | SQL-like query builder & schema | **Native (Zero deps)** | Tiny bundle footprint, executes as fast as raw SQL, fine-grained control | Newer ecosystem, fewer community extensions and plugins |
| **Prisma** | TypeScript | Declarative DSL & generated client | **Limited (requires Accelerate/WASM)** | World-class DX, auto-generated migrations, Prisma Studio UI | Heavy query engine binary; N+1 risks with relations; lacks full SQL feature coverage |
| **Kysely** | TypeScript | Pure query builder | **Native (Zero deps)** | 100% type-safe SQL, autocomplete for tables/columns, modular dialect adapters | Manual migration management required; no declarative schema model |
| **TypeORM** | TypeScript | Active Record & Data Mapper | **Poor (Heavy reflection)** | Familiar pattern for Java/C# developers, deep NestJS integration | Complex relation hydration bugs; slow maintenance cadence |
| **Sequelize** | JavaScript | Active Record | **Poor** | Battle-tested, supports legacy Node.js projects | Weak TypeScript typings, dated query API patterns |
| **SQLAlchemy 2.0** | Python | Data Mapper & Core SQL | **N/A (Python standard)** | Unmatched flexibility, robust unit-of-work pattern, async engine | Steep learning curve, verbose configuration |
| **Raw SQL** | Any | Native SQL statements | **Native** | Complete engine feature access, zero abstraction penalty, exact EXPLAIN control | Manual type generation, repetitive boilerplate, potential SQL injection if unparameterized |

---

## Decision Checklist

Before finalizing database and ORM selection:

- [ ] **Application Context**: Have you identified whether deployment is edge, serverless, or long-running containers?
- [ ] **Access Patterns**: Is the workload OLTP (high concurrency, low latency, normalized) or OLAP (large aggregations, analytical scans)?
- [ ] **Connection Lifecycle**: Will database connections persist (containers) or spin up per request (serverless/edge needing pooling)?
- [ ] **Consistency Requirements**: Is strict ACID serializability mandatory, or is eventual consistency acceptable?
- [ ] **Type Safety & DX**: Does the team prioritize developer velocity (Prisma) or raw runtime performance and control (Drizzle/Kysely)?
- [ ] **Migration Autonomy**: Does the tooling support zero-downtime deployment pipelines (expand/contract)?

---

## Anti-Patterns

| Anti-Pattern | Why It Fails | Recommended Alternative |
|:---|:---|:---|
| **PostgreSQL by Default** | Simple desktop apps, CLI tools, or tiny embedded services do not need Postgres server processes. | Use SQLite for embedded, local, or single-process setups. |
| **Heavy ORM on Edge Functions** | Shipping Prisma engines or reflection-heavy ORMs into Cloudflare Workers inflates bundle sizes and causes cold-start latency. | Choose Drizzle ORM, Kysely, or raw SQL over fetch-based edge drivers. |
| **Direct Serverless DB Connections** | Opening hundreds of direct PostgreSQL connections from stateless Lambda functions exhausts database connection limits. | Deploy a connection pooler (PgBouncer, Supavisor, Neon pooled endpoints) or use HTTP drivers. |
| **Ignoring Database Extensions** | Re-implementing search, geospatial math, or vector indexing in application memory when the database natively supports it. | Leverage PostgreSQL extensions (`pg_trgm`, `PostGIS`, `pgvector`). |
