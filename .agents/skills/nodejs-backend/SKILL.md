---
name: nodejs-backend
description: Production Node.js backend engineering and architectural decision-making — framework selection (Express/Fastify/Nest), native TypeScript runtime, layered architecture, REST/GraphQL patterns, auth, database integration, and Redis-backed BullMQ job queues.
harness: universal
allowed-tools:
  - Read
  - Write
  - Edit
  - Glob
  - Grep
  - AskUserQuestion
disallowed-tools:
  - WebFetch
  - WebSearch
---

# Node.js Backend

Pure orchestrator for enterprise-grade Node.js backend engineering, system architecture, API design, and asynchronous queue processing. Employs progressive disclosure to dispatch directly into modular reference guides based on task scope.

## Core Engineering Principles & Guardrails

- **Event Loop Awareness**: Never block the single-threaded event loop with heavy synchronous CPU tasks or blocking filesystem calls (`fs.readFileSync`). Offload CPU intensive tasks or use worker threads.
- **Centralized Error Handling**: Catch and normalize all async errors at application boundaries using dedicated middleware or global handlers. Never expose raw stack traces or internal secrets to clients.
- **Strict Boundary Validation**: Validate all untrusted input at ingress points (HTTP body, query parameters, headers, external API payloads) using schema libraries (e.g. Zod).
- **Queue Safety & Hygiene**: Never pass large data payloads (raw buffers, multi-megabyte payloads) through Redis job queues — store data in object storage or DB and pass identifiers only. Always configure explicit concurrency limits and Dead Letter Queues (DLQ) with exponential backoff for mission-critical jobs.

## Dispatch Routing Table

| Backend Domain | Core Focus & Triggers | Reference Guide |
|---|---|---|
| **Architecture & Runtime Decisions** | Framework selection (Express, Fastify, NestJS, Hono), Node.js 22+ runtime, native TypeScript (`--experimental-strip-types`), ESM vs CommonJS, layered architecture, centralized error handling, event loop offloading, boundary validation, and security/testing checklists. | [`references/architecture/decisions-and-runtime.md`](references/architecture/decisions-and-runtime.md) |
| **Production Backend Patterns** | Production REST/GraphQL API implementations, middleware pipelines, JWT & session authentication, database patterns (PostgreSQL connection pools, MongoDB/Mongoose, Prisma, transactions), Redis caching, and standardized response envelopes. | [`references/patterns/backend-patterns-playbook.md`](references/patterns/backend-patterns-playbook.md) |
| **Queue Architecture & Background Jobs** | Redis-backed BullMQ queues, worker concurrency control, graceful shutdown hooks, delayed & cron/scheduled jobs, parent-child job flow DAGs, rate-limiting, and DLQ failure strategies. | [`references/queues/bullmq-job-processing.md`](references/queues/bullmq-job-processing.md) |

## Progressive Disclosure Workflow

1. **Classify Scope**: Identify whether the task requires high-level architectural decision-making, API/database pattern implementation, or background job processing.
2. **Load Focused Reference**: Open ONLY the designated reference guide matching the detected scope into context.
3. **Execute with Production Rigor**: Follow layered separation of concerns, enforce boundary validation, and maintain test coverage.

## Cross-Domain Handoffs

- **Clean Code & Refactoring**: Consult `clean-code` for general refactoring heuristics, naming conventions, and code smell elimination.
- **Language Level Idioms**: Refer to `language-pro-advisory` (`references/javascript.md`) for modern ECMAScript idioms and V8 engine optimizations.
- **Post-Run Quality Check**: Invoke `post-run-review` upon completing major backend architectural changes or new service implementations.
