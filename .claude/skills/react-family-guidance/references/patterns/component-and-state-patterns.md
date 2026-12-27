# Advanced Component Patterns & State Architecture

> Comprehensive guide for production React patterns, state management selection, compound components, and Zustand architectures.

---

## 1. Component Design Principles

### Component Categories

| Category | Primary Responsibility | State Posture |
|---|---|---|
| **Server Component** | Data fetching, database access, static content | Zero client state |
| **Client Component** | User interactivity, browser APIs, local state | `useState`, `useReducer`, DOM effects |
| **Presentational** | Visual rendering, formatting, layout | Props only (pure) |
| **Container / Orchestrator** | Business logic, state coordination, data passing | Manages state, passes handlers down |

### Foundational Design Rules
- **One Responsibility per Component:** Keep components focused and concise.
- **Props Down, Events Up:** Never mutate props; pass callbacks upward.
- **Composition over Inheritance:** Leverage children and slots to assemble rich interfaces.
- **Colocation:** Keep state and styles closest to where they are rendered.

---

## 2. Advanced Component Patterns

### Compound Components Pattern
Compound components share implicit state through a scoped Context, giving callers full layout flexibility while managing state automatically (e.g. Tabs, Accordion, Select, Modal).

```typescript
import React, { createContext, useContext, useState } from 'react';

type TabsContextValue = {
  activeTab: string;
  setActiveTab: (id: string) => void;
};

const TabsContext = createContext<TabsContextValue | null>(null);

function useTabsContext() {
  const context = useContext(TabsContext);
  if (!context) throw new Error('Tabs compound components must be rendered inside <Tabs>');
  return context;
}

export function Tabs({ defaultTab, children }: { defaultTab: string; children: React.ReactNode }) {
  const [activeTab, setActiveTab] = useState(defaultTab);
  return (
    <TabsContext.Provider value={{ activeTab, setActiveTab }}>
      <div className="tabs-container">{children}</div>
    </TabsContext.Provider>
  );
}

Tabs.List = function TabList({ children }: { children: React.ReactNode }) {
  return <div role="tablist" className="tabs-list">{children}</div>;
};

Tabs.Trigger = function TabTrigger({ value, children }: { value: string; children: React.ReactNode }) {
  const { activeTab, setActiveTab } = useTabsContext();
  const isActive = activeTab === value;
  return (
    <button
      role="tab"
      aria-selected={isActive}
      className={`tab-trigger ${isActive ? 'active' : ''}`}
      onClick={() => setActiveTab(value)}
    >
      {children}
    </button>
  );
};

Tabs.Content = function TabContent({ value, children }: { value: string; children: React.ReactNode }) {
  const { activeTab } = useTabsContext();
  if (activeTab !== value) return null;
  return <div role="tabpanel" className="tab-content">{children}</div>;
};
```

### Render Props vs Custom Hooks
- **Custom Hooks (`use...`):** Preferred default for reusable stateful logic without JSX coupling (e.g. `useDebounce`, `useWindowSize`, `useLocalStorage`).
- **Render Props:** Use when a component owns rendering layout or lifecycle wrapping and needs to provide dynamic scoped state to user-defined JSX (e.g. virtualized lists, tooltip positioning).

```typescript
// Custom Hook Pattern
export function useDebounce<T>(value: T, delayMs: number): T {
  const [debouncedValue, setDebouncedValue] = useState(value);
  useEffect(() => {
    const handler = setTimeout(() => setDebouncedValue(value), delayMs);
    return () => clearTimeout(handler);
  }, [value, delayMs]);
  return debouncedValue;
}
```

### State Reducer Pattern
Invert control of state changes by allowing callers to intercept and modify actions before they are applied by the reducer:

```typescript
type ToggleState = { on: boolean };
type ToggleAction = { type: 'toggle' } | { type: 'reset' };

type StateReducer = (state: ToggleState, action: ToggleAction) => ToggleState;

export function useToggleWithReducer(customReducer?: StateReducer) {
  const defaultReducer: StateReducer = (state, action) => {
    switch (action.type) {
      case 'toggle': return { on: !state.on };
      case 'reset': return { on: false };
      default: return state;
    }
  };

  const reducer = customReducer ?? defaultReducer;
  return useReducer(reducer, { on: false });
}
```

---

## 3. State Management Selection & Architecture

### State Taxonomy & Decision Aid

```
Is the state from an external server/database?
  → YES: React Query / SWR / RTK Query (DO NOT copy to client store)
  → NO: Continue

Is the state needed across distinct, distant routes or subtrees?
  → NO: Local useState / useReducer (or lift to parent)
  → YES: Continue

Is the state low-frequency or scoped to a single feature section?
  → YES: React Context + useReducer
  → NO (Global app store): Zustand (or Jotai for atomic primitives)
```

| State Type | Characteristics | Recommended Solution |
|---|---|---|
| **Local** | Component-specific, transient UI toggles | `useState`, `useReducer` |
| **Subtree** | Scoped compound components, form context | React Context |
| **Global Client** | User settings, cart, modals, audio player | **Zustand** (recommended) |
| **Server Cache** | API data, pagination, revalidation, caching | **React Query** / **SWR** |
| **URL State** | Filter parameters, sort order, search queries | `nuqs`, Next.js `useSearchParams` |

---

## 4. Zustand Store Architecture

### Standard Store with Middleware & Selectors
Always wrap stores with `devtools`, `persist`, and `subscribeWithSelector`:

```typescript
import { create } from 'zustand';
import { devtools, persist, subscribeWithSelector } from 'zustand/middleware';

interface CartItem {
  id: string;
  name: string;
  price: number;
  quantity: number;
}

interface CartState {
  items: CartItem[];
  isOpen: boolean;
}

interface CartActions {
  addItem: (item: CartItem) => void;
  removeItem: (id: string) => void;
  toggleCart: () => void;
  clearCart: () => void;
}

type CartStore = CartState & CartActions;

export const useCartStore = create<CartStore>()(
  subscribeWithSelector(
    devtools(
      persist(
        (set) => ({
          items: [],
          isOpen: false,
          addItem: (item) =>
            set(
              (state) => {
                const existing = state.items.find((i) => i.id === item.id);
                if (existing) {
                  return {
                    items: state.items.map((i) =>
                      i.id === item.id ? { ...i, quantity: i.quantity + item.quantity } : i
                    ),
                  };
                }
                return { items: [...state.items, item] };
              },
              false,
              'cart/addItem'
            ),
          removeItem: (id) =>
            set(
              (state) => ({ items: state.items.filter((i) => i.id !== id) }),
              false,
              'cart/removeItem'
            ),
          toggleCart: () => set((state) => ({ isOpen: !state.isOpen }), false, 'cart/toggleCart'),
          clearCart: () => set({ items: [] }, false, 'cart/clearCart'),
        }),
        { name: 'cart-storage' }
      )
    )
  )
);

// Granular Selectors: Prevent unnecessary re-renders
export const useCartItems = () => useCartStore((state) => state.items);
export const useCartTotal = () =>
  useCartStore((state) => state.items.reduce((sum, item) => sum + item.price * item.quantity, 0));
export const useIsCartOpen = () => useCartStore((state) => state.isOpen);
```

### Slices Pattern for Large Codebases
Divide massive stores into domain-specific slices that merge into a single root store:

```typescript
import { StateCreator } from 'zustand';

export interface UserSlice {
  user: { id: string; name: string } | null;
  setUser: (user: { id: string; name: string } | null) => void;
}

export interface SettingsSlice {
  theme: 'light' | 'dark';
  setTheme: (theme: 'light' | 'dark') => void;
}

export type RootStore = UserSlice & SettingsSlice;

export const createUserSlice: StateCreator<RootStore, [], [], UserSlice> = (set) => ({
  user: null,
  setUser: (user) => set({ user }),
});

export const createSettingsSlice: StateCreator<RootStore, [], [], SettingsSlice> = (set) => ({
  theme: 'light',
  setTheme: (theme) => set({ theme }),
});

export const useRootStore = create<RootStore>()((...a) => ({
  ...createUserSlice(...a),
  ...createSettingsSlice(...a),
}));
```

---

## 5. Anti-Patterns & Pitfalls

| Anti-Pattern | Why It Fails | Recommended Alternative |
|---|---|---|
| **Mirroring Server Data into Client Store** | Introduces two competing sources of truth that inevitably desynchronize. | Keep server data in React Query / SWR; keep UI state in Zustand. |
| **Object Destructuring from Store Hook** | `const { items, isOpen } = useCartStore()` triggers re-renders on ANY store update. | Use atomic selectors: `useCartStore(s => s.items)`. |
| **Deep Prop Drilling (5+ levels)** | Fragile signatures; intermediate components re-render needlessly. | Compound components or scoped Context. |
| **Huge Monolithic Components** | Difficult to test, maintain, or optimize render cycles. | Split into atomic presentation and orchestrator components. |
