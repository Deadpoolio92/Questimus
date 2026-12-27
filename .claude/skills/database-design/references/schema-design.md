# Schema Modeling & Data Integrity

Comprehensive guidelines for relational schema modeling, normalization, constraint design, indexing strategies, and data integrity enforcement.

---

## Core Principle: Model the Domain First

> **UI changes constantly; domain models endure.**
> Do not design tables to match frontend view-models or form structures. Model real-world business entities, invariant constraints, and relationship cardinalities. The database is the ultimate guardian of data integrity.

---

## 4-Phase Schema Engineering Lifecycle

```text
Requirements & Domain Concepts
       │
       ▼
┌─────────────────────────────────────────────────────────────┐
│ Phase 1: DOMAIN ANALYSIS                                    │
│ • Identify business entities and core invariants            │
│ • Map relationship cardinalities (1:1, 1:N, M:N)            │
│ • Classify workload: OLTP (normalized) vs OLAP (analytical) │
└─────────────────────────────────────────────────────────────┘
       │
       ▼
┌─────────────────────────────────────────────────────────────┐
│ Phase 2: RELATIONAL MODELING & NORMALIZATION                │
│ • Normalize to 3NF/BCNF to eliminate write anomalies        │
│ • Select primary key strategy (UUID vs BigInt vs ULID)      │
│ • Define foreign keys with strict ON DELETE semantics       │
│ • Enforce field types, NOT NULL, CHECK, and UNIQUE rules    │
└─────────────────────────────────────────────────────────────┘
       │
       ▼
┌─────────────────────────────────────────────────────────────┐
│ Phase 3: ACCESS PATTERN OPTIMIZATION                        │
│ • Plan B-Tree, composite, and partial indexes               │
│ • Order composite index columns (equality before range)     │
│ • Deliberately denormalize only for proven hot read paths   │
│ • Add audit timestamps (`created_at`, `updated_at`)         │
└─────────────────────────────────────────────────────────────┘
       │
       ▼
┌─────────────────────────────────────────────────────────────┐
│ Phase 4: EVOLUTION & VERIFICATION                           │
│ • Audit schema with `references/schema-design-checklist.md` │
│ • Validate Prisma schemas via `scripts/schema_validator.py` │
│ • Deploy using zero-downtime migrations (`migrations.md`)   │
└─────────────────────────────────────────────────────────────┘
       │
       ▼
Production-Ready Relational Schema
```

---

## Normalization Principles

Normalization organizes columns and tables to minimize redundancy and prevent insert, update, and delete anomalies.

### Normal Forms Summary

| Form | Invariant Rule | Violation Example | Remediation |
|:---|:---|:---|:---|
| **1NF** | Column values must be atomic; no repeating groups or comma-separated lists | `product_ids = '101,102,103'` | Move repeated values into a dedicated child table |
| **2NF** | Meets 1NF + all non-key attributes must depend on the *entire* primary key (no partial dependencies) | In composite key `(order_id, product_id)`, storing `customer_name` | Move `customer_name` to `customers` table referenced by `orders` |
| **3NF** | Meets 2NF + no non-key attribute may depend on another non-key attribute (no transitive dependencies) | Storing `postal_code` and derived `city_name` in `users` | Move `city_name` to a lookup table keyed by `postal_code` |
| **BCNF** | Meets 3NF + every determinant must be a candidate key | Overlapping candidate keys with non-trivial dependencies | Decompose tables so every functional dependency starts from a candidate key |

### 1st Normal Form (1NF)

```sql
-- BAD: Non-atomic list stored in a text column
CREATE TABLE orders (
  id INT PRIMARY KEY,
  product_ids VARCHAR(255)  -- '101,102,103' -> Unindexable, unjoinable!
);

-- GOOD: Normalized child relation
CREATE TABLE orders (
  id INT PRIMARY KEY,
  customer_id INT NOT NULL REFERENCES customers(id)
);

CREATE TABLE order_items (
  id INT PRIMARY KEY,
  order_id INT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id INT NOT NULL REFERENCES products(id),
  quantity INT NOT NULL CHECK (quantity > 0)
);
```

### 2nd Normal Form (2NF)

```sql
-- BAD: customer_name depends only on customer_id, not on (order_id, product_id)
CREATE TABLE order_items (
  order_id INT,
  product_id INT,
  customer_name VARCHAR(100),  -- Redundant on every line item!
  quantity INT,
  PRIMARY KEY (order_id, product_id)
);

-- GOOD: Dependent entity moved to parent table
CREATE TABLE customers (
  id INT PRIMARY KEY,
  name VARCHAR(100) NOT NULL
);

CREATE TABLE orders (
  id INT PRIMARY KEY,
  customer_id INT NOT NULL REFERENCES customers(id)
);
```

### 3rd Normal Form (3NF)

```sql
-- BAD: country depends on postal_code (transitive dependency: customer_id -> postal_code -> country)
CREATE TABLE customers (
  id INT PRIMARY KEY,
  postal_code VARCHAR(10) NOT NULL,
  country VARCHAR(50) NOT NULL
);

-- GOOD: Normalized location lookup
CREATE TABLE postal_codes (
  code VARCHAR(10) PRIMARY KEY,
  country VARCHAR(50) NOT NULL
);

CREATE TABLE customers (
  id INT PRIMARY KEY,
  postal_code VARCHAR(10) NOT NULL REFERENCES postal_codes(code)
);
```

### Deliberate Denormalization

Denormalization trades storage space and write complexity for query read performance. Only denormalize when measured query bottlenecks justify it:

| Scenario | Denormalization Pattern | Trade-off / Safeguard |
|:---|:---|:---|
| **High-Volume E-Commerce Orders** | Duplicate `price_at_purchase` into `order_items` | Mandatory historical snapshot; price changes must not alter past invoices |
| **Read-Heavy Dashboard Summaries** | Maintain `total_amount` or `item_count` on parent `orders` | Must be updated atomically via triggers or application transactions |
| **Complex Aggregation Scans** | Materialized views with periodic or incremental refresh | Eventual consistency; must handle stale data tolerances |

---

## Data Types Guide

Choosing tight, precise data types saves disk storage, keeps buffer caches hot, and enforces validation at the hardware level.

### Strings

| Type | Best For | Rules & Sizing |
|:---|:---|:---|
| `VARCHAR(n)` | Names, emails, URLs, user input | Always specify reasonable upper bound (`VARCHAR(255)`, `VARCHAR(100)`). Avoid unbounded allocations. |
| `CHAR(n)` | Fixed-length identifiers | Country codes (`CHAR(2)`), currency codes (`CHAR(3)`), SHA256 hashes (`CHAR(64)`). Space-padded in standard SQL. |
| `TEXT` | Unbounded markdown, blog posts, logs | PostgreSQL handles `TEXT` identically to `VARCHAR` internally, but `VARCHAR(n)` prevents accidental multi-gigabyte payloads. |

### Numerics

| Type | Precision / Range | Best For | Never Use For |
|:---|:---|:---|:---|
| `SMALLINT` | -32,768 to 32,767 | Days of week, status codes, small sequences | Identifiers with growth potential |
| `INT` / `INTEGER` | -2.1B to +2.1B | Standard entity IDs, inventory counts, scores | Tables that will cross millions of rows annually |
| `BIGINT` | -9.22 × 10^18 to +9.22 × 10^18 | Distributed IDs, large transaction tables | Tiny lookups (wastes index memory) |
| `DECIMAL(p,s)` | Exact fixed precision (e.g., `DECIMAL(12,2)`) | **Money, billing, tax rates, financial balances** | **NEVER use FLOAT/REAL for currency!** |
| `FLOAT` / `DOUBLE` | IEEE floating-point approximation | Scientific metrics, coordinates, physics simulations | Anything requiring exact penny accuracy |

### Date & Time

- **Always store in UTC**: Use `TIMESTAMPTZ` in PostgreSQL or `TIMESTAMP` in standard SQL. Never store timestamps as naive strings.
- **Audit Columns**: Every table should include:
  ```sql
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
  ```

### Semi-Structured Data: JSON vs JSONB

- **Relational by Default**: If a property is queried, joined, sorted, or constrained, store it as a normalized column.
- **JSONB (PostgreSQL)**: Use for polymorphic third-party webhook payloads, user preference bags, or dynamic form schemas.
- Index JSONB using GIN indexes: `CREATE INDEX idx_user_prefs ON users USING GIN (preferences);`.

---

## Primary Key Strategies

Every table MUST have a declared primary key.

| Strategy | SQL Syntax Example | Pros | Cons / When to Avoid |
|:---|:---|:---|:---|
| **BIGINT Auto-Increment** | `id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY` | Compact (8 bytes), sequential, optimal B-Tree index clustering, fastest joins | Leaks row count and velocity; single point of ID generation in multi-region setups |
| **UUID v7 (Time-Ordered)** | `id UUID PRIMARY KEY DEFAULT uuid_generate_v7()` | Universally unique, client-generatable, time-sortable, B-Tree friendly | 16 bytes (twice BIGINT size); requires modern generator extension |
| **UUID v4 (Random)** | `id UUID PRIMARY KEY DEFAULT gen_random_uuid()` | Universally unique, secure against guessing | Fragments B-Tree indexes on large tables; causes page splits and high cache churn |
| **Composite Key** | `PRIMARY KEY (student_id, course_id)` | Natural fit for junction tables; eliminates redundant surrogate ID column | Complex foreign key references if used as parent table |

---

## Relationships & Cardinality Modeling

### 1. One-to-Many (1:N)
The most common relational pattern. Place foreign key on the "Many" side:
```sql
CREATE TABLE authors (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(100) NOT NULL
);

CREATE TABLE books (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  author_id BIGINT NOT NULL REFERENCES authors(id) ON DELETE RESTRICT,
  title VARCHAR(255) NOT NULL
);
CREATE INDEX idx_books_author ON books(author_id);
```

### 2. Many-to-Many (M:N)
Model via an explicit junction / associative table:
```sql
CREATE TABLE enrollments (
  student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  course_id BIGINT NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  enrolled_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  grade VARCHAR(5),
  PRIMARY KEY (student_id, course_id)
);
CREATE INDEX idx_enrollments_course ON enrollments(course_id);
```

### 3. Self-Referencing (Hierarchies & Trees)
```sql
CREATE TABLE categories (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  parent_id BIGINT REFERENCES categories(id) ON DELETE CASCADE
);
CREATE INDEX idx_categories_parent ON categories(parent_id);
```

### 4. Polymorphic Associations
Relational databases enforce integrity best through explicit foreign keys rather than string `commentable_type` columns:
```sql
-- Preferred Relational Pattern: Mutually exclusive typed foreign keys with CHECK
CREATE TABLE comments (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  body TEXT NOT NULL,
  post_id BIGINT REFERENCES posts(id) ON DELETE CASCADE,
  photo_id BIGINT REFERENCES photos(id) ON DELETE CASCADE,
  CHECK (
    (post_id IS NOT NULL AND photo_id IS NULL) OR
    (post_id IS NULL AND photo_id IS NOT NULL)
  )
);
CREATE INDEX idx_comments_post ON comments(post_id) WHERE post_id IS NOT NULL;
CREATE INDEX idx_comments_photo ON comments(photo_id) WHERE photo_id IS NOT NULL;
```

---

## Constraints & Integrity Rules

Constraints protect data integrity independently of bugs in application code.

1. **Foreign Key Integrity**:
   - `ON DELETE RESTRICT` (default): Prevent parent deletion if children exist (e.g. customers with orders).
   - `ON DELETE CASCADE`: Automatically remove children when parent is deleted (e.g. order items when order is dropped).
   - `ON DELETE SET NULL`: Retain child record with nullified reference when parent is removed.
2. **UNIQUE Constraints**:
   - Ensure single-column uniqueness: `email VARCHAR(255) UNIQUE NOT NULL`.
   - Ensure composite uniqueness: `UNIQUE (organization_id, slug)`.
3. **CHECK Constraints**:
   - Enforce domain ranges: `CHECK (discount_percentage BETWEEN 0 AND 100)`.
   - Prevent impossible temporal states: `CHECK (end_time > start_time)`.
   - Non-negative balances: `CHECK (balance >= 0)`.

---

## Indexing Strategy & Engine Performance

Indexes accelerate search and join operations at the cost of write overhead and storage.

### When to Create Indexes

- **Always Index Foreign Keys**: Missing FK indexes is the #1 cause of slow JOINs and cascading lock contention.
- **Filter Columns**: Columns appearing in frequent `WHERE` clauses.
- **Sorting & Grouping Columns**: Columns in `ORDER BY` and `GROUP BY` operations.
- **Selective Columns**: Indexes are most effective when filtering down to <5-10% of total rows.

### Index Types

| Index Type | Engine Support | Best For | Query Syntax Example |
|:---|:---|:---|:---|
| **B-Tree** | All SQL Engines | Equality, range scans (`<`, `>`, `<=`, `>=`), sorting | `WHERE age >= 21 ORDER BY age` |
| **Hash** | PostgreSQL, MySQL | Exact equality matches only | `WHERE session_token = 'xyz'` |
| **GIN (Generalized Inverted)** | PostgreSQL | Full-text search, JSONB documents, array inclusion | `WHERE tags @> ARRAY['sql']` |
| **GiST / SP-GiST** | PostgreSQL | Geometric data, PostGIS coordinates, range types | `WHERE geo_point && ST_MakeEnvelope(...)` |
| **HNSW / IVFFlat** | PostgreSQL (pgvector) | Vector similarity search (cosine, L2, dot product) | `ORDER BY embedding <=> '[0.1, 0.2, ...]' LIMIT 5` |
| **Partial Index** | PostgreSQL, SQLite | Subsets of rows; saves space and write amplification | `CREATE INDEX idx_active_users ON users(id) WHERE is_active = true;` |

### Composite Index Column Ordering (ESR Rule)

When creating a composite index `(col_a, col_b, col_c)`:
1. **Equality columns first**: Columns filtered with `=` or `IN`.
2. **Sort columns second**: Columns used in `ORDER BY`.
3. **Range columns last**: Columns filtered with `<`, `>`, `BETWEEN`.

```sql
CREATE INDEX idx_orders_user_status_date ON orders (user_id, status, created_at);

-- Uses index efficiently (user_id equality, status equality, created_at range/sort)
SELECT * FROM orders WHERE user_id = 42 AND status = 'shipped' ORDER BY created_at DESC;

-- Does NOT utilize index efficiently (querying status alone misses leading column user_id)
SELECT * FROM orders WHERE status = 'shipped';
```

---

## Query Optimization & N+1 Prevention

### Detecting the N+1 Query Problem

```python
# ANTI-PATTERN: N+1 query explosion (1 query for orders + N queries for customers)
orders = db.query("SELECT * FROM orders LIMIT 100")
for order in orders:
    customer = db.query(f"SELECT * FROM customers WHERE id = {order.customer_id}")

# SOLUTION: Single relational JOIN or eager batching
orders_with_customers = db.query("""
    SELECT o.id, o.total, c.name, c.email
    FROM orders o
    JOIN customers c ON o.customer_id = c.id
    LIMIT 100
""")
```

### EXPLAIN ANALYZE Diagnostic Rubric

Run `EXPLAIN ANALYZE` on suspect queries. Watch out for:
- `Seq Scan` on tables with >10,000 rows (indicates missing index).
- High discrepancies between `estimated rows` and `actual rows` (run `ANALYZE table_name;` to update planner statistics).
- `Sort Method: external merge Disk` (indicates `work_mem` exhaustion; sort spilled to disk).

---

## Engine Optimization Reference

For deep PostgreSQL engine optimization rules, connection pooling parameters, locking diagnostics, and query plan recipes, consult the authoritative guide in [`references/postgres/`](postgres/AGENTS.md).
