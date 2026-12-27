# NoSQL & Document Modeling

Architectural principles, schema patterns, and indexing strategies for document-oriented databases (MongoDB, CouchDB, Firestore, DynamoDB).

---

## Core Philosophy: Query-Driven Modeling

> **In relational modeling, you model entities first and queries second.**
> **In document modeling, you model the queries and access patterns first.**

Document databases do not optimize for arbitrary ad-hoc JOINs. You design the document structure to satisfy the specific read/write access patterns of your application tier. Data that is accessed together should generally be stored together.

---

## Embedding vs Referencing Decision Matrix

The central decision in document design is whether to embed child data as an internal array/object or store it in a separate collection referenced by an identifier.

| Architectural Factor | Prefer Embedding | Prefer Referencing |
|:---|:---|:---|
| **Access Pattern** | Data is almost always retrieved together in the same query | Data is frequently queried independently or aggregated separately |
| **Relationship Cardinality** | 1:1 or 1:few (bounded array: e.g. 1 user to 2-3 addresses) | 1:many or 1:squillions (unbounded array: e.g. 1 sensor to millions of logs) |
| **Document Size Limit** | Total document size stays well below the 16MB BSON limit | Risk of approaching or exceeding 16MB |
| **Update Frequency** | Child data is static or updated alongside the parent | Child data changes frequently and independently of parent |
| **Atomicity & Transactions** | Single-document updates are natively atomic without transactions | Cross-document transactions required for multi-collection consistency |

---

## Structural Examples

### 1. Embedded Document Pattern

Best for tightly coupled entities accessed together:

```json
{
  "_id": "order_987654",
  "customer": {
    "id": "cust_123",
    "name": "Alex Mercer",
    "email": "alex@example.com"
  },
  "shipping_address": {
    "street": "100 Innovation Way",
    "city": "Austin",
    "state": "TX",
    "postal_code": "78701"
  },
  "items": [
    {
      "product_id": "prod_001",
      "sku": "KEY-MECH-RGB",
      "quantity": 1,
      "unit_price": 129.99
    },
    {
      "product_id": "prod_042",
      "sku": "CABLE-USB-C",
      "quantity": 2,
      "unit_price": 14.50
    }
  ],
  "total_amount": 158.99,
  "created_at": "2026-10-16T10:00:00Z"
}
```

### 2. Referenced Document Pattern

Best for independent lifecycles or unbounded collections:

```json
// Collection: orders
{
  "_id": "order_987654",
  "customer_id": "cust_123",
  "total_amount": 158.99,
  "status": "shipped",
  "created_at": "2026-10-16T10:00:00Z"
}

// Collection: customers
{
  "_id": "cust_123",
  "name": "Alex Mercer",
  "email": "alex@example.com",
  "tier": "enterprise"
}
```

---

## Advanced Document Design Patterns

### 1. The Subset Pattern (Mitigate Large Working Sets)
When documents contain large histories (e.g. 10,000 product reviews), embedding everything inflates document size and exhausts RAM cache.
- **Pattern**: Embed only the top 10 most recent reviews directly inside the `products` document.
- **Overflow**: Store the complete review archive in a separate `reviews` collection, fetched only on pagination.

### 2. The Bucket Pattern (Time-Series & Event Streams)
Instead of creating 1 document per second for IoT sensor metrics (creating millions of small documents):
- **Pattern**: Group events into a single document per hour containing an array of 60-3600 readings:
  ```json
  {
    "sensor_id": "temp_sensor_east",
    "date_bucket": "2026-10-16T10:00:00Z",
    "count": 60,
    "readings": [
      { "timestamp": "2026-10-16T10:00:01Z", "temp": 22.4 },
      { "timestamp": "2026-10-16T10:00:02Z", "temp": 22.5 }
    ]
  }
  ```

### 3. The Attribute Pattern (E-Commerce Facets & Filters)
When products share common fields but have dozens of varying characteristics (clothing size/color vs electronics voltage/watts):
- **Pattern**: Model variable fields as key-value pairs in an indexed array:
  ```json
  {
    "_id": "prod_88",
    "title": "Running Shoes",
    "specs": [
      { "k": "color", "v": "blue" },
      { "k": "size", "v": "10.5" },
      { "k": "weight_oz", "v": 9.2 }
    ]
  }
  ```
  Index with a single index: `db.products.createIndex({ "specs.k": 1, "specs.v": 1 })`.

### 4. Extended Reference Pattern
Embed the 2 or 3 most frequently displayed fields of a referenced entity into the child document to eliminate `$lookup` joins on read:
- Store `customer_name` and `customer_email` directly inside `orders`, even if the full customer profile lives in `customers`.

---

## Schema Versioning in Document Stores

Document databases are schema-flexible, meaning documents with different structures can coexist in the same collection.

### 1. The Schema Version Property
Every document should carry an integer schema version:
```json
{
  "_id": "user_101",
  "schema_version": 2,
  "first_name": "Sarah",
  "last_name": "Connor"
}
```

### 2. Dual-Version Handling at Application Layer
```typescript
interface UserV1 {
  schema_version: 1;
  name: string; // "Sarah Connor"
}

interface UserV2 {
  schema_version: 2;
  first_name: string;
  last_name: string;
}

function normalizeUser(doc: UserV1 | UserV2): UserV2 {
  if (doc.schema_version === 1) {
    const [first, ...rest] = doc.name.split(" ");
    return {
      schema_version: 2,
      first_name: first,
      last_name: rest.join(" "),
    };
  }
  return doc;
}
```

---

## MongoDB Indexing Strategies

### Compound Indexing & The ESR Rule
Order compound index fields according to:
1. **E**quality: Fields tested with exact matches (`{ status: "active" }`).
2. **S**ort: Fields tested in `.sort({ created_at: -1 })`.
3. **R**ange: Fields tested with `<, >, $in, $gte` (`{ age: { $gte: 21 } }`).

```javascript
// Query: db.orders.find({ customer_id: 123, status: "completed", total: { $gt: 50 } }).sort({ created_at: -1 })
// Optimal ESR Index:
db.orders.createIndex({ customer_id: 1, status: 1, created_at: -1, total: 1 });
```

### Index Types

```javascript
// Single Field Index
db.users.createIndex({ email: 1 }, { unique: true });

// Multikey Index (indexes each item in an array)
db.articles.createIndex({ tags: 1 });

// Text Search Index
db.articles.createIndex({ title: "text", summary: "text" });

// Geospatial 2dsphere Index
db.stores.createIndex({ location: "2dsphere" });

// TTL (Time-To-Live) Index: Automatically purge documents after 7 days
db.sessions.createIndex({ last_accessed_at: 1 }, { expireAfterSeconds: 604800 });
```

---

## Anti-Patterns in Document Databases

| Anti-Pattern | Root Problem | Proper Alternative |
|:---|:---|:---|
| **Unbounded Arrays** | Embedding comments, logs, or sensor data directly in an array causes documents to hit the 16MB cap and bloat memory. | Move unbounded series to a separate collection or bucket pattern. |
| **Relational Emulation via `$lookup`** | Running complex multi-collection `$lookup` joins on every web request turns Mongo into a slow SQL engine. | Pre-aggregate data or denormalize using the Extended Reference pattern. |
| **Missing Compound Indexes on Sorted Filters** | Sorting on a field not covered by an index forces MongoDB to perform an in-memory sort (spilling to disk or failing at 32MB). | Build compound indexes following the ESR rule. |
| **Massive Deeply Nested Structures** | 6 levels of nesting makes updates complex and projection cumbersome. | Flatten the document model to 2-3 logical layers max. |
