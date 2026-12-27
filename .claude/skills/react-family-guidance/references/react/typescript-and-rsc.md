# React TypeScript Integration & Server Components (RSC)

> Extracted from `react-dev`: Strongly typed React patterns, React 18-19 type safety, generic components, and React Server Components mental models.

---

## 1. Type-Safe React Architectural Principles

Type-safe React provides compile-time guarantees, catches render bugs before execution, and guarantees confident refactoring across teams.

### When to Apply
- Building strongly typed React components and design systems.
- Implementing reusable generic components (data tables, selects, lists).
- Typing DOM event handlers, forms, refs, and custom hooks.
- Adopting React 19 features (Actions, Server Components, `use()`, `useActionState`, `useOptimistic`).
- Integrating type-safe routing frameworks (TanStack Router, React Router v7).

---

## 2. React 19 Breaking Changes & Modern Patterns

### Ref as a Regular Prop (`forwardRef` Deprecated)
In React 19, `forwardRef` is no longer needed. Pass `ref` directly as a component prop:

```typescript
// React 19: ref is a standard prop
type ButtonProps = {
  ref?: React.Ref<HTMLButtonElement>;
  variant?: 'primary' | 'secondary';
} & React.ComponentPropsWithoutRef<'button'>;

export function Button({ ref, variant = 'primary', children, ...props }: ButtonProps) {
  return (
    <button ref={ref} className={`btn-${variant}`} {...props}>
      {children}
    </button>
  );
}
```

### Form Mutations with `useActionState` (Replaces `useFormState`)
```typescript
import { useActionState } from 'react';
import { updateUserAction } from '@/actions/user';

type FormState = {
  errors?: Record<string, string[]>;
  success?: boolean;
};

export function ProfileForm({ userId }: { userId: string }) {
  const [state, formAction, isPending] = useActionState<FormState, FormData>(
    async (prevState, formData) => {
      return await updateUserAction(userId, formData);
    },
    { success: false }
  );

  return (
    <form action={formAction}>
      <input name="displayName" disabled={isPending} />
      {state.errors?.displayName && <p>{state.errors.displayName[0]}</p>}
      <button type="submit" disabled={isPending}>
        {isPending ? 'Saving...' : 'Save Profile'}
      </button>
    </form>
  );
}
```

### Promise & Context Unwrapping with `use()`
The `use()` hook unwraps promises or React contexts directly inside render branches:

```typescript
import { use, Suspense } from 'react';

// Server Component initiates fetch without awaiting
export default function Page({ params }: { params: { id: string } }) {
  const userPromise = fetchUser(params.id);
  return (
    <Suspense fallback={<div>Loading user...</div>}>
      <UserProfile userPromise={userPromise} />
    </Suspense>
  );
}

// Client Component unwraps with use()
'use client';
export function UserProfile({ userPromise }: { userPromise: Promise<User> }) {
  const user = use(userPromise); // Suspends until resolved
  return <h1>{user.name}</h1>;
}
```

---

## 3. Strongly Typed Component Props

### Extending Native HTML Elements
Extend `React.ComponentPropsWithoutRef<'element'>` to pass standard HTML attributes (ARIA tags, styling classes, event handlers):

```typescript
type TextInputProps = {
  label: string;
  error?: string;
} & React.ComponentPropsWithoutRef<'input'>;

export function TextInput({ label, error, id, ...rest }: TextInputProps) {
  return (
    <div className="input-field">
      <label htmlFor={id}>{label}</label>
      <input id={id} aria-invalid={Boolean(error)} {...rest} />
      {error && <span role="alert">{error}</span>}
    </div>
  );
}
```

### Children & Render Props Typing
```typescript
type ContainerProps = {
  children: React.ReactNode;             // Any renderable node
  headerIcon?: React.ReactElement;       // Exactly one React element
  renderFooter?: (status: string) => React.ReactNode; // Render prop function
};
```

### Discriminated Unions for Variant Props
Prevent mutually exclusive or impossible prop combinations at compile time:

```typescript
type ActionButtonProps =
  | { variant: 'link'; href: string; onClick?: never }
  | { variant: 'button'; onClick: () => void; href?: never };

export function ActionButton(props: ActionButtonProps) {
  if (props.variant === 'link') {
    return <a href={props.href}>Navigate</a>;
  }
  return <button type="button" onClick={props.onClick}>Execute</button>;
}
```

---

## 4. DOM Events Typing

Always use specific React event types for accurate autocomplete and event target access:

```typescript
// Mouse Events
function handleClick(e: React.MouseEvent<HTMLButtonElement>) {
  console.log('Button clicked at coordinates:', e.clientX, e.clientY);
}

// Form Submissions
function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
  e.preventDefault();
  const formData = new FormData(e.currentTarget);
  const email = formData.get('email');
}

// Input Changes
function handleChange(e: React.ChangeEvent<HTMLInputElement>) {
  console.log('Input value:', e.target.value);
}

// Keyboard Navigation
function handleKeyDown(e: React.KeyboardEvent<HTMLInputElement>) {
  if (e.key === 'Escape') {
    e.currentTarget.blur();
  }
}
```

---

## 5. Hooks Typing Conventions

### `useState`
Always provide explicit generics when state can be `null`, `undefined`, or a union:
```typescript
const [user, setUser] = useState<User | null>(null);
const [status, setStatus] = useState<'idle' | 'loading' | 'success' | 'error'>('idle');
```

### `useRef`
Distinguish DOM references (immutable element ref initialized with `null`) from mutable variables:
```typescript
// DOM Element Ref: always check with ?.
const inputRef = useRef<HTMLInputElement>(null);

// Mutable Variable Ref: direct access, no ?. required
const timerRef = useRef<number>(0);
```

### `useReducer`
Use discriminated unions for actions to enforce strict payload validation:
```typescript
type CounterState = { count: number };
type CounterAction =
  | { type: 'increment'; step?: number }
  | { type: 'decrement'; step?: number }
  | { type: 'reset'; to: number };

function counterReducer(state: CounterState, action: CounterAction): CounterState {
  switch (action.type) {
    case 'increment':
      return { count: state.count + (action.step ?? 1) };
    case 'decrement':
      return { count: state.count - (action.step ?? 1) };
    case 'reset':
      return { count: action.to };
  }
}
```

### Custom Hooks Tuple Return
Append `as const` so TypeScript infers a fixed-length tuple rather than an array of unions:
```typescript
export function useToggle(initialValue = false) {
  const [value, setValue] = useState(initialValue);
  const toggle = useCallback(() => setValue((v) => !v), []);
  return [value, toggle] as const;
}
```

---

## 6. React Server Components (RSC) & Server Actions

### Core Mental Model
- **Server Components:** Default in Next.js App Router and React 19. Run exclusively on the server, have zero footprint in the browser bundle, and can access backend databases and filesystems directly.
- **Client Components (`'use client'`):** Mark interactivity entry points (state, browser event listeners, DOM effects). Keep them as leaf components in the render tree.
- **Server Actions (`'use server'`):** Asynchronous functions executed on the server, callable directly from forms or client event handlers with built-in CSRF protection and progressive enhancement.

```typescript
// app/actions/todos.ts
'use server';

import { revalidatePath } from 'next/cache';

export async function createTodo(formData: FormData) {
  const title = formData.get('title') as string;
  await db.todo.create({ data: { title, completed: false } });
  revalidatePath('/todos');
}
```

---

## 7. Strict Compiler Rules: ALWAYS & NEVER

### ALWAYS
- Type event parameters with specific `React.*Event<TargetElement>` types.
- Provide explicit generic type annotations on `useState` when state accepts `null` or union types.
- Extend `React.ComponentPropsWithoutRef<'element'>` for wrapper components.
- Use discriminated unions for variant-driven props.
- Use `as const` on custom hook tuple returns.
- Prefer `ref` as a regular prop in React 19.
- Use `useActionState` for managing form submission cycles.

### NEVER
- Never use `any` for event handlers or props.
- Never use `JSX.Element` for children; always use `React.ReactNode`.
- Never use `forwardRef` in React 19+ codebases.
- Never use deprecated `useFormState`.
- Never mix Server and Client components in the same file.
- Never await promises on the server when passing them to `use()` in a Client Component.
