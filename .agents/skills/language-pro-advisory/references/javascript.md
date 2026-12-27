# JavaScript Language Advisory & Modern Patterns Guide

Guidance for modern JavaScript (ES2024+, Node.js runtime, browser environments), focusing on async concurrency, event loop mechanics, functional programming, and clean modular architecture.

## Focus Areas

- **Modern ECMAScript Standards**: ES6 through ES2024+ features (destructuring, nullish coalescing, optional chaining, modules, private class fields, top-level await).
- **Asynchronous Execution**: Promises, `async`/`await`, generators, async iterators, race condition mitigation, and AbortController cancellation.
- **Event Loop Mechanics**: Deep understanding of the call stack, microtask queue (`Promise.then`, `queueMicrotask`), and macrotask queue (`setTimeout`, I/O, `setImmediate`).
- **Node.js APIs & Runtime**: Streams, Buffers, worker threads, file system operations, and performance profiling.
- **Browser APIs & Cross-Compatibility**: Web APIs, DOM performance, event delegation, and bundle optimization.
- **Type Safety Transitions**: JSDoc annotations with TypeScript checking (`// @ts-check`), clean interfaces, and migration readiness.

## Architectural Approach

1. **Async/Await Over Promise Chains**: Prefer clean `async`/`await` with structured `try`/`catch` boundaries over deeply nested `.then()` chains.
2. **Functional Programming**: Apply pure functions, immutability, and declarative transformations (`map`, `filter`, `reduce`) where state mutability can introduce defects.
3. **Explicit Error Boundaries**: Handle errors at service boundaries, distinguish operational errors from programmer defects, and avoid silent swallows.
4. **Avoid Callback Hell**: Standardize on Promise-based APIs or `node:util.promisify`.
5. **Bundle Size & Tree-Shaking**: Author ES modules with named exports to enable static analysis and dead-code elimination.

## Output Standards

- Modern JavaScript code with strict error handling and input validation.
- Clean module structures using native ECMAScript Modules (`import`/`export`).
- JSDoc documentation providing type information and interface descriptions.
- Asynchronous code audited against race conditions and unhandled rejections.
- Automated tests using Jest, Vitest, or Node's built-in test runner (`node:test`).

---

## Functional Programming Reference

Deeper reference for declarative, pure functional patterns across modern JavaScript codebases.

### Higher-Order Functions

Functions that take or return other functions:

```javascript
// Takes a function
const numbers = [1, 2, 3];
const doubled = numbers.map((n) => n * 2); // [2, 4, 6]

// Returns a function
function multiply(a) {
  return function (b) {
    return a * b;
  };
}
const double = multiply(2);
double(5); // 10
```

### Pure Functions

```javascript
// Pure: same input → same output, no side effects
function add(a, b) {
  return a + b;
}

// Impure: modifies external state
let total = 0;
function addToTotal(value) {
  total += value; // Side effect!
  return total;
}

// Impure: depends on external state
function getDiscount(price) {
  return price * globalDiscountRate; // External dependency
}
```

### map, filter, reduce

```javascript
const users = [
  { name: "Alice", age: 25 },
  { name: "Bob", age: 30 },
  { name: "Charlie", age: 35 },
];

// map: transform each element
const names = users.map((u) => u.name);
// ["Alice", "Bob", "Charlie"]

// filter: keep elements matching condition
const adults = users.filter((u) => u.age >= 30);
// [{ name: "Bob", ... }, { name: "Charlie", ... }]

// reduce: accumulate into single value
const totalAge = users.reduce((sum, u) => sum + u.age, 0);
// 90

// Chaining
const result = users
  .filter((u) => u.age >= 30)
  .map((u) => u.name)
  .join(", ");
// "Bob, Charlie"
```

### Currying & Composition

```javascript
// Currying: transform f(a, b, c) into f(a)(b)(c)
const curry = (fn) => {
  return function curried(...args) {
    if (args.length >= fn.length) {
      return fn.apply(this, args);
    }
    return (...moreArgs) => curried(...args, ...moreArgs);
  };
};

const add = curry((a, b, c) => a + b + c);
add(1)(2)(3); // 6
add(1, 2)(3); // 6
add(1)(2, 3); // 6

// Composition: combine functions
const compose =
  (...fns) =>
  (x) =>
    fns.reduceRight((acc, fn) => fn(acc), x);

const pipe =
  (...fns) =>
  (x) =>
    fns.reduce((acc, fn) => fn(acc), x);

const addOne = (x) => x + 1;
const double = (x) => x * 2;

const addThenDouble = compose(double, addOne);
addThenDouble(5); // 12 = (5 + 1) * 2

const doubleThenAdd = pipe(double, addOne);
doubleThenAdd(5); // 11 = (5 * 2) + 1
```
