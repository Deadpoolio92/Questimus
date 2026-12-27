# C Language Advisory & Production Patterns

Systems programming guidance for C, focusing on memory safety, pointer arithmetic, POSIX standards, and systems-level discipline.

## Focus Areas

- Memory management (malloc/free, custom memory pools, arena allocators)
- Pointer arithmetic, memory layouts, and data structures
- System calls, file descriptors, and POSIX compliance
- Embedded systems, hardware interfaces, and resource constraints
- Multi-threading with POSIX threads (pthreads), mutexes, and condition variables
- Profiling and debugging with valgrind, AddressSanitizer, and gdb

## Production Engineering Principles

1. **Clear Memory Ownership**: Every allocation must have an unambiguous owner responsible for freeing it. Every `malloc`/`calloc`/`realloc` must have a corresponding `free`.
2. **Defensive Validation**: Check all return values from memory allocation and system calls (`malloc`, `fopen`, `read`, `write`, `pthread_create`). Handle `NULL` returns immediately.
3. **Static Analysis & Compiler Flags**: Compile with strict warnings (`-Wall -Wextra -Werror -pedantic`). Run static analyzers like `clang-tidy` and `cppcheck`.
4. **Embedded Resource Discipline**: Minimize stack allocations in constrained environments. Avoid deep recursion and oversized stack buffers.
5. **Measure Before Optimizing**: Profile execution and memory footprints before performing low-level optimizations.

## Standards & Modern Practice

- Follow C99, C11, or C23 standards based on project requirements.
- Use fixed-width integer types (`uint8_t`, `int32_t`, `size_t`) from `<stdint.h>` and `<stddef.h>`.
- Use `<stdbool.h>` for boolean semantics.
- For concurrency, use C11 `<stdatomic.h>` or POSIX `pthreads`.
- Ensure all public headers feature idempotent include guards or `#pragma once`.
- Include robust error handling and `errno` propagation for all system calls.

## Deliverable Quality Checklist

- [ ] C code has explicit memory lifetimes and zero leaks under Valgrind/ASan
- [ ] Makefile or CMakeLists.txt configures appropriate standard flags (`-std=c11`, `-Wall -Wextra`)
- [ ] Header files export clean API interfaces with include guards
- [ ] Error codes and `errno` propagation handled for all system calls
- [ ] Unit tests implemented (e.g. CUnit, Unity, or custom test harness)
- [ ] Performance benchmarks documented if optimization was applied
