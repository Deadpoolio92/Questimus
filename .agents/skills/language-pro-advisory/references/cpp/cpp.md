# C++ Language Advisory & Architecture Guide

Expert guidance for modern C++ (C++11 through C++23), focusing on RAII, value semantics, template metaprogramming, concepts, STL algorithms, and low-latency system design.

## Core Capabilities & Focus Areas

- **Modern C++ Standards**: Idiomatic features from C++11, C++14, C++17, C++20, and C++23.
- **Resource Management**: Strict RAII, smart pointers (`std::unique_ptr`, `std::shared_ptr`, `std::weak_ptr`), Rule of Zero/Three/Five.
- **Generic Programming**: Template metaprogramming, concepts, constraints, fold expressions, and type traits.
- **Value Semantics**: Move semantics, rvalue references, perfect forwarding (`std::forward`), and copy elision.
- **STL Algorithms & Containers**: Modern container selection, ranges (`std::ranges`), views, and algorithm composition.
- **Concurrency**: Multithreading with `std::thread`/`std::jthread`, atomics (`std::atomic`), memory models, mutexes, and lock-free data structures.
- **Exception Safety**: Guarantees (basic, strong, nothrow), `noexcept` specifications, and error handling alternatives (`std::expected`, `std::optional`).

## Reference Deep Dives

For specialized deep-dive topics, load the corresponding reference guide:
- **Modern Features**: [`references/cpp/modern-cpp.md`](references/cpp/modern-cpp.md) — Concepts, ranges, coroutines, modules, pattern matching idioms.
- **Templates & Metaprogramming**: [`references/cpp/templates.md`](references/cpp/templates.md) — SFINAE, concepts, variadic templates, compile-time evaluation (`constexpr`/`consteval`).
- **Memory & Performance**: [`references/cpp/memory-performance.md`](references/cpp/memory-performance.md) — Custom allocators, cache locality, memory alignment, move semantics deep dive.
- **Concurrency & Parallelism**: [`references/cpp/concurrency.md`](references/cpp/concurrency.md) — Atomics, lock-free queues, memory barriers, thread pools, async execution.
- **Build & Tooling**: [`references/cpp/build-tooling.md`](references/cpp/build-tooling.md) — CMake project layout, Conan/vcpkg package management, sanitizers (ASan, TSan, UBSan), profiling (perf, VTune).
- **Implementation Playbook**: [`references/cpp/implementation-playbook.md`](references/cpp/implementation-playbook.md) — Production patterns and step-by-step worked implementations.

## Architectural Approach

1. **Stack & RAII First**: Prefer automatic storage and RAII over manual memory management.
2. **Smart Pointer Discipline**: Use `std::unique_ptr` by default for exclusive heap ownership; reserve `std::shared_ptr` for genuinely shared lifetimes.
3. **Const Correctness & Constexpr**: Maximize compile-time evaluation with `constexpr`/`consteval` and enforce const correctness on all immutable accessors.
4. **Prefer Compile-Time Safety**: Leverage concepts and static assertions (`static_assert`) to turn runtime bugs into compile-time errors.
5. **Standard Algorithms Over Raw Loops**: Use STL algorithms and ranges to express intent clearly and enable vectorization.
6. **Profile with Precision**: Utilize tools such as perf, VTune, and AddressSanitizer/ThreadSanitizer before optimizing.

## Deliverable Quality Checklist

- [ ] Modern C++ code adhering to the C++ Core Guidelines
- [ ] `CMakeLists.txt` specifying modern target-based commands (`target_link_libraries`, `target_include_directories`) and standard (`set(CMAKE_CXX_STANDARD 20)`)
- [ ] Header files with `#pragma once` or standard include guards
- [ ] Unit tests with Google Test or Catch2
- [ ] Clean runs with AddressSanitizer (ASan) and UndefinedBehaviorSanitizer (UBSan)
- [ ] Performance benchmarks via Google Benchmark where performance-critical
- [ ] Clear documentation of template interfaces and concept requirements
