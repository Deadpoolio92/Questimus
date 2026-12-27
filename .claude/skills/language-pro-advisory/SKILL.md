---
name: language-pro-advisory
description: Professional programming language advisory and production design patterns across C, C++, Go, JavaScript, Python 3.12+, and Rust — idioms, concurrency, memory/borrow checker safety, testing strategies, and modern framework patterns.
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

# Language Pro Advisory

Unified multi-language programming advisory orchestrator spanning C, C++, Go, JavaScript, Python 3.12+, and Rust. Employs a pure orchestrator router architecture to provide progressive disclosure — detecting project language context dynamically and loading only the target language guide into context on demand.

## Core Engineering Principles & Guardrails

- **Language-Native Idioms**: Produce idiomatic code adhering to each ecosystem's official standards and guidelines (C11/C23, C++ Core Guidelines, Effective Go, Modern ES2024+, PEP 8/type annotations, Rust 2021/2024 idioms).
- **Memory & Safety Discipline**: Enforce strict memory safety — explicit ownership in C/C++, borrow checker and zero-cost abstractions in Rust, runtime garbage collection and memory pooling in Go, Python, and JavaScript.
- **Concurrency Correctness**: Implement ecosystem-appropriate concurrency primitives (pthreads in C, `std::jthread`/atomics in C++, goroutines/channels/sync in Go, async/await and event loop in JavaScript/Node, asyncio in Python, Tokio/channels in Rust) while preventing race conditions, deadlocks, and leaks.
- **Progressive Disclosure**: Never load multiple language guides simultaneously into context. Load only the specific language reference file required for the detected project or task.

## Language Autodetection Matrix

Autodetect the target language by inspecting the project root manifests and file extensions:

| Language | Project Manifests & Build Files | File Extensions | Primary Reference Guide |
|---|---|---|---|
| **C** | `Makefile`, `CMakeLists.txt`, `meson.build` | `.c`, `.h` | [`references/c.md`](references/c.md) |
| **C++** | `CMakeLists.txt`, `conanfile.txt`, `vcpkg.json` | `.cpp`, `.hpp`, `.cc`, `.cxx`, `.hxx` | [`references/cpp/cpp.md`](references/cpp/cpp.md) |
| **Go** | `go.mod`, `go.sum`, `go.work` | `.go` | [`references/go.md`](references/go.md) |
| **JavaScript** | `package.json`, `pnpm-lock.yaml`, `deno.json` | `.js`, `.mjs`, `.cjs` | [`references/javascript.md`](references/javascript.md) |
| **Python** | `pyproject.toml`, `requirements.txt`, `Pipfile` | `.py`, `.pyi` | [`references/python/python.md`](references/python/python.md) |
| **Rust** | `Cargo.toml`, `Cargo.lock`, `rust-toolchain.toml` | `.rs` | [`references/rust.md`](references/rust.md) |

## Dispatch Routing Table

When intent or manifest matches a language, route immediately to its dedicated reference guide:

| Language Domain | Focus & Modern Capabilities | Reference Path |
|---|---|---|
| **C** | C11/C23 standards, pointer arithmetic, manual memory pools, POSIX, pthreads, valgrind/gdb debugging | [`references/c.md`](references/c.md) |
| **C++** | C++11–C++23 features, RAII, smart pointers, templates/concepts, move semantics, STL, atomics, sanitizers | [`references/cpp/cpp.md`](references/cpp/cpp.md) |
| **Go** | Go 1.22+, goroutines/channels, sync.Pool/errgroup, slog, table-driven tests, microservices layout | [`references/go.md`](references/go.md) |
| **JavaScript** | ES2024+, async/await, event loop microtasks, pure functions, currying/composition, Node/browser APIs | [`references/javascript.md`](references/javascript.md) |
| **Python** | Python 3.12+, typing/generics, asyncio, pytest, uv/ruff, Django, FastAPI endpoint intake workflows | [`references/python/python.md`](references/python/python.md) |
| **Rust** | Rust 2021/2024 edition, ownership/lifetimes, Tokio async, thiserror/anyhow, clap CLI interview flow | [`references/rust.md`](references/rust.md) |

## Progressive Disclosure Protocol

1. **Detect Context**: Check project root manifests and source file extensions. If ambiguous or multi-language (e.g. polyglot monorepo), clarify the target scope with the user via `ask_user_question`.
2. **Load Target Guide**: Open ONLY the corresponding reference guide into context.
3. **Sub-Reference Deep Dives**:
   - For C++ deep dives, open specialized references under `references/cpp/` (`modern-cpp.md`, `memory-performance.md`, `concurrency.md`, `templates.md`, `build-tooling.md`, `implementation-playbook.md`).
   - For Python deep dives, open specialized playbooks under `references/python/` (`async-patterns-playbook.md`, `testing-patterns-playbook.md`).

## Interactive Gates & Text-Mode Fallback

- When scaffolding new architectures, CLI tools (Rust clap), or endpoints (FastAPI), follow the structured interview phases before generating production code.
- **Text-Mode Fallback**: When interactive prompts are unavailable, output the diagnostic questions or proposed implementation plan in plain text and pause for user confirmation before proceeding.

## Cross-Domain Handoffs

- **Code Formatting & Clean Architecture**: Route general code style, refactoring, and readability polishing to `clean-code`.
- **Quality Verification**: Before finishing any advisory or scaffolding run, invoke the `post-run-review` skill against the run.
