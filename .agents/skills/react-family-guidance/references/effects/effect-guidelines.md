# Effect Management & Alternatives Guidelines

> Extracted from `react-useeffect`: Guidelines from official React documentation on eliminating unnecessary Effects, calculating derived state during render, and choosing correct alternatives.

---

## 1. Core Mental Model: Effects are an Escape Hatch

Effects are an **escape hatch** from the React paradigm. They are designed exclusively to synchronize React components with external systems (browser DOM APIs, non-React widgets, network connections, web sockets).

**If no external system is involved, you should not be using `useEffect`.**

---

## 2. Quick Reference Table

| Situation | ❌ DON'T | ✅ DO |
|---|---|---|
| Derived state from props or state | `useState` + `useEffect` | Calculate during render |
| Expensive transformations | `useEffect` to populate state | `useMemo` |
| Resetting state when a prop changes | `useEffect` with `setState` | Pass `key` prop to component |
| Responding to user interactions | `useEffect` listening to state change | Handle inside event handler |
| Notifying parent of state changes | `useEffect` calling parent `onChange` | Invoke parent callback in event handler |
| Data fetching without cleanup | Naked `useEffect` without abort controller | `useEffect` with cleanup / abort OR framework loader / React Query |

---

## 3. When You DO Need Effects

1. **Synchronizing with External Systems:** Subscribing to non-React browser APIs (`window.addEventListener('resize', ...)`, intersection observers, geolocation).
2. **Subscriptions to External Stores:** Subscribing to custom third-party stores (prefer `useSyncExternalStore` when possible).
3. **Analytics & Telemetry:** Firing an impression event because a component actually appeared on screen.
4. **Data Fetching with Cleanup:** When writing manual network calls, always implement an `AbortController` cleanup to avoid race conditions.

---

## 4. When You DON'T Need Effects

1. **Transforming Data for Rendering:** Calculate directly at the top level of the component body. It re-runs automatically on every render with zero overhead.
2. **Handling User Events:** Put state transformations and API triggers directly inside the click/submit event handler. You know the exact cause of the event.
3. **Deriving State:** Simply compute values: `const fullName = `${firstName} ${lastName}`;`.
4. **Chaining State Updates:** Calculate all next states in the event handler rather than setting state A to trigger an effect that sets state B.

---

## 5. Effect Decision Tree

```
Need to respond to something?
│
├── User interaction (click, submit, keyboard, drag)?
│   └── Use EVENT HANDLER (never sync state to fire action)
│
├── Component appeared on screen or external system changed?
│   └── Use EFFECT with proper cleanup
│
├── Props or state changed and need a computed/filtered value?
│   └── CALCULATE DURING RENDER (wrap in useMemo only if expensive)
│
└── Need to reset entire component state when an entity ID changes?
    └── Pass a unique KEY PROP to the component from the parent
```

---

## 6. Detailed Guides
- [alternatives.md](alternatives.md) - Deep dive on `useMemo`, `key` prop, state lifting, and `useSyncExternalStore`.
- [anti-patterns.md](anti-patterns.md) - Real-world anti-patterns with before/after refactoring examples.
