# Core React Principles & Performance Best Practices

> Comprehensive engineering guide for React architecture, component design, and performance optimization from Vercel Engineering.

---

## 1. Architectural Foundations

### Component Structure & Responsibility
- **Single Responsibility Principle:** Each component should do one conceptual thing well (render a card, orchestrate a form, manage a layout).
- **Colocate Related Logic:** Keep sub-components, custom hooks, and styling close to where they are consumed.
- **Props Down, Events Up:** Unidirectional data flow ensures predictable state transitions and effortless debugging.
- **Presentational vs Container Components:** Keep data fetching and business orchestration in container/page components; keep presentational components pure and driven by props.

### State Placement & Locality
- **Local State (`useState` / `useReducer`):** Default choice. Keep state in the lowest common ancestor that requires it.
- **Subtree State (React Context):** Use for theme, locale, or deeply nested compound components. Never use raw context for rapidly changing high-frequency values.
- **Global Client State (Zustand):** Use for cross-cutting application state (user session, global modals, playback state).
- **Server State (React Query / SWR):** Remote server data must NOT be copied into client state stores. Maintain server cache separately.
- **URL State (`useSearchParams` / `nuqs`):** Filter criteria, pagination, search queries, and active tabs belong in query parameters for linkability and browser history.

### Clean JSX & Declarative Rendering
- **Avoid Nested Ternaries:** Extract complex conditional UI branches into dedicated helper components or guarded early returns.
- **Explicit Conditionals:** Avoid `count && <Badge />` when `count` can be `0` (which renders `0` into the DOM). Use `count > 0 ? <Badge /> : null` or `Boolean(count) && <Badge />`.
- **Stable Keys:** Always supply a stable, unique ID as the `key` prop in lists. Never use array index when items can be filtered, sorted, added, or deleted.
- **Hoist Static JSX:** Hoist constant elements outside of component renders to avoid redundant React element creation.

---

## 2. Accessibility (a11y) & Resilient Error Boundaries

### Accessibility Checklist
- **Semantic HTML:** Prefer native `<button>`, `<nav>`, `<main>`, `<dialog>`, and `<header>` over `<div onClick=...>` elements.
- **Accessible Names:** Ensure all interactive elements have accessible names via `aria-label`, `aria-labelledby`, or visible text.
- **Keyboard Navigation:** Ensure focusable elements are reachable via `Tab` / `Shift+Tab` and triggerable via `Enter` or `Space`.
- **Color Contrast & Focus Rings:** Never remove `outline: none` without providing an explicit `:focus-visible` ring.

### Error Boundaries
- **Placement Strategy:**
  - *Root Boundary:* Catches fatal crashes, displays a user-friendly recovery page, logs telemetry.
  - *Route / Feature Boundary:* Isolates route failures so the rest of the application remains interactive.
  - *Widget Boundary:* Wraps high-risk or third-party widgets (e.g. charts, embeds) so widget errors don't crash the parent page.
- **Recovery:** Always offer an explicit "Try Again" / retry trigger that resets the error boundary state.

---

## 3. Vercel Engineering Performance Optimization Guide

Comprehensive 45-rule performance system prioritized by real-world impact.

| Priority | Category | Impact | Focus |
|---|---|---|---|
| **1** | **Eliminating Waterfalls** | **CRITICAL** | Await deferral, Promise.all, Suspense boundaries |
| **2** | **Bundle Size Optimization** | **CRITICAL** | Barrel import elimination, dynamic imports, deferred loading |
| **3** | **Server-Side Performance** | **HIGH** | React.cache(), LRU caching, RSC serialization minimization |
| **4** | **Client-Side Data Fetching** | **MEDIUM-HIGH** | SWR deduplication, global event listener pooling |
| **5** | **Re-render Optimization** | **MEDIUM** | State read deferral, memoized subtrees, derived state |
| **6** | **Rendering Performance** | **MEDIUM** | Content visibility, hydration flicker elimination, SVG precision |
| **7** | **JavaScript Performance** | **LOW-MEDIUM** | Set/Map lookups, combined iterations, early returns |
| **8** | **Advanced Patterns** | **LOW** | Stable event handler refs, useLatest callbacks |

---

### Priority 1: Eliminating Waterfalls (CRITICAL)

#### 1.1 Defer Await Until Needed (`async-defer-await`)
Move `await` calls directly into the branch or component where data is consumed instead of blocking early execution:
```typescript
// BAD: Blocks entire function even if user has cached profile
async function handleUser(userId: string) {
  const profile = await fetchProfile(userId);
  if (isCached(userId)) return getCached(userId);
  return profile;
}

// GOOD: Await only when cache misses
async function handleUser(userId: string) {
  if (isCached(userId)) return getCached(userId);
  const profile = await fetchProfile(userId);
  return profile;
}
```

#### 1.2 Parallel Execution (`async-parallel`)
Execute independent async calls concurrently using `Promise.all`:
```typescript
// BAD: Sequential waterfall (Takes T1 + T2)
const user = await fetchUser(id);
const posts = await fetchPosts(id);

// GOOD: Parallel execution (Takes max(T1, T2))
const [user, posts] = await Promise.all([fetchUser(id), fetchPosts(id)]);
```

#### 1.3 Strategic Suspense Boundaries (`async-suspense-boundaries`)
Wrap slower or secondary data-fetching components in `<Suspense>` so critical UI renders immediately without waiting for slow backend endpoints.

---

### Priority 2: Bundle Size Optimization (CRITICAL)

#### 2.1 Avoid Barrel File Imports (`bundle-barrel-imports`)
Import directly from specific submodules rather than monolithic barrel files:
```typescript
// BAD: Loads hundreds of unneeded icons/components
import { LucideCheck } from 'lucide-react';

// GOOD: Direct submodule import or optimized package import
import LucideCheck from 'lucide-react/dist/esm/icons/check';
```

#### 2.2 Dynamic Component Imports (`bundle-dynamic-imports`)
Lazy-load heavy client components (rich text editors, chart libraries, modals):
```typescript
import dynamic from 'next/dynamic';

const HeavyEditor = dynamic(() => import('@/components/Editor'), {
  loading: () => <p>Loading editor...</p>,
  ssr: false,
});
```

#### 2.3 Defer Third-Party Scripts (`bundle-defer-third-party`)
Load analytics, telemetry, and customer support chat widgets after hydration using `next/script` with `strategy="afterInteractive"` or `strategy="lazyOnload"`.

---

### Priority 3: Server-Side Performance (HIGH)

#### 3.1 Per-Request Deduplication with `React.cache()` (`server-cache-react`)
Wrap server data fetching functions in `React.cache()` to share data across multiple server components in the same render pass:
```typescript
import { cache } from 'react';

export const getUser = cache(async (id: string) => {
  return db.user.findUnique({ where: { id } });
});
```

#### 3.2 Minimize Data Serialization at RSC Boundaries (`server-serialization`)
Pass only the specific fields required by Client Components across the serialization boundary:
```typescript
// BAD: Serializes 50 unused fields across RSC wire
<UserProfile user={fullDatabaseUserRecord} />

// GOOD: Serializes only required presentation props
<UserProfile name={user.name} avatarUrl={user.avatarUrl} />
```

---

### Priority 4: Client-Side Data Fetching (MEDIUM-HIGH)

#### 4.1 Automatic Request Deduplication with SWR / React Query (`client-swr-dedup`)
Use caching query libraries to prevent redundant simultaneous network requests when multiple components mount requesting the same key.

#### 4.2 Deduplicate Global Event Listeners (`client-event-listeners`)
Attach global listeners (`window.addEventListener('resize', ...)`, keydown listeners) through a single centralized hook or listener manager rather than per-component instances.

---

### Priority 5: Re-render Optimization (MEDIUM)

#### 5.1 Defer State Reads to Usage Point (`rerender-defer-reads`)
Avoid subscribing high-level components to rapidly changing state values when only a child callback requires that state:
```typescript
// BAD: Parent re-renders on every keystroke
function Parent() {
  const [text, setText] = useState('');
  return (
    <div>
      <Input value={text} onChange={setText} />
      <ExpensiveList />
    </div>
  );
}

// GOOD: Isolate text state inside an input wrapper component
function Parent() {
  return (
    <div>
      <IsolatedInput />
      <ExpensiveList />
    </div>
  );
}
```

#### 5.2 Functional `setState` Updates (`rerender-functional-setstate`)
Use functional updates to eliminate state dependencies inside `useCallback` or effect hooks:
```typescript
// Callback remains stable forever across renders
const increment = useCallback(() => {
  setCount((c) => c + 1);
}, []);
```

#### 5.3 Lazy State Initialization (`rerender-lazy-state-init`)
Pass an initializer function to `useState` for expensive computations:
```typescript
// BAD: calculateExpensiveInitialState runs on EVERY render
const [data, setData] = useState(calculateExpensiveInitialState());

// GOOD: Initializer runs ONLY once on mount
const [data, setData] = useState(() => calculateExpensiveInitialState());
```

---

### Priority 6: Rendering Performance (MEDIUM)

#### 6.1 CSS `content-visibility` for Long Lists (`rendering-content-visibility`)
For off-screen elements in long lists or dashboards, apply CSS `content-visibility: auto` to skip rendering work until elements scroll near the viewport.

#### 6.2 Animate Div Wrappers Instead of SVG Elements (`rendering-animate-svg-wrapper`)
Browser layout engines handle transform and opacity animations significantly faster on standard `<div>` wrappers than on complex SVG elements.

---

### Priority 7: JavaScript Performance (LOW-MEDIUM)

- **Set and Map Lookups:** Convert collections to `Set` or `Map` when performing repeated `O(1)` membership lookups in render paths.
- **Combined Iterations:** Combine chained `.filter().map()` operations into a single loop or reduce pass when processing thousands of items.
- **Early Exits:** Return early from calculation loops as soon as a match or terminal condition is met.

---

### Priority 8: Advanced Patterns (LOW)

- **`useLatest` Callback Ref Pattern:** When an async callback or subscription needs the latest state value without re-triggering effects or re-attaching listeners, store the value in a `useRef`.
