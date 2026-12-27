---
name: react-family-guidance
description: Comprehensive React and Next.js architectural engineering — Next.js 14/15 App Router, Server Components (RSC), advanced component patterns, Zustand state management, production UI component recipes, TypeScript integration, and strict useEffect management.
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

# React & Next.js Family Guidance

Pure orchestrator skill for production React and Next.js engineering. Routes tasks across 6 specialized disciplines with progressive disclosure.

## Core Principles & Tool Posture

- **RSC First:** Default to Server Components; push Client Components to the leaves of the render tree.
- **Effect Minimization:** If a value can be computed from props or state during render, never sync it with `useEffect`.
- **State Locality:** Keep state as close as possible to where it is used; lift up only when genuinely shared.
- **Progressive Loading:** Load only the relevant discipline reference into context. Avoid loading multiple deep guides simultaneously.

## Dispatch Routing Table

Map user queries and engineering tasks to the appropriate reference guide:

| Discipline | Trigger Queries & Task Scopes | Reference Document |
| :--- | :--- | :--- |
| **Next.js App Router** | App router, Server/Client components, data fetching, multi-layer caching, Server Actions, Route Handlers, middleware, streaming, `next.config.js` | [app-router.md](references/nextjs/app-router.md) |
| **Core React Principles** | Component structure, state placement, rendering performance, memoization, virtualization, error boundaries, a11y, clean JSX | [best-practices.md](references/react/best-practices.md) |
| **TypeScript & RSC** | Strongly typed props, generic components, discriminated unions, React 19 hooks (`useActionState`, `use()`), ref-as-prop, server component types | [typescript-and-rsc.md](references/react/typescript-and-rsc.md)<br>• [generic-components.md](references/react/generic-components.md)<br>• [server-components.md](references/react/server-components.md) |
| **Advanced Patterns & State** | Compound Components, Render Props, custom hooks, State Reducer, Zustand stores & slices, Context + Reducer architectures | [component-and-state-patterns.md](references/patterns/component-and-state-patterns.md) |
| **Production UI Recipes** | 12 battle-tested component recipes (Modal, Drawer, Toast, Dropdown, Tabs, Accordion, Data Table, Infinite Scroll, Command Palette, etc.), loading & error states | [recipes.md](references/ui/recipes.md)<br>• [ui-patterns.md](references/ui/ui-patterns.md) |
| **Effect Management** | Eliminating unnecessary `useEffect`, render-time calculations, event handlers vs effects, cleanup lifecycles, race conditions | [effect-guidelines.md](references/effects/effect-guidelines.md)<br>• [alternatives.md](references/effects/alternatives.md)<br>• [anti-patterns.md](references/effects/anti-patterns.md) |

## Progressive Disclosure Workflow

1. **Classify Intent:** Map the user's task or codebase question to one of the 6 disciplines in the dispatch table above.
2. **Targeted Reference Loading:** Read only the primary reference document required for the task.
3. **Execution & Validation:**
   - Enforce Server Components as the default boundary in App Router projects.
   - Verify all derived state is computed during render rather than synchronized via effects.
   - Enforce explicit TypeScript typing (no `any`, precise event types, discriminated union props).
4. **Cross-Domain Handoffs:**
   - Consult `clean-code` for structural code quality, readability, and refactoring guidelines.
   - Consult `language-pro-advisory` (`references/languages/javascript.md`) for JS/TS language-level idioms.
   - Run `post-run-review` upon completing major architectural features, migrations, or consolidations.
