# Production UI Component Recipes

> 12 battle-tested UI component recipes, async state patterns, error handling, and form submission recipes for React.

---

## Part 1: Core Async UI State Recipes (from `react-ui-patterns`)

### 1. The Golden Rule of Loading States
Only show a loading indicator when there is NO existing cached data to render:

```typescript
// CORRECT: Keeps existing data on screen during background refetches
const { data, loading, error, refetch } = useGetItemsQuery();

if (error) return <ErrorState error={error} onRetry={refetch} />;
if (loading && !data) return <LoadingState />; // Only on cold load
if (!data?.items.length) return <EmptyState />;

return <ItemList items={data.items} />;

// WRONG: Flashes a blank spinner on every background refetch!
if (loading) return <LoadingState />;
```

### 2. Surface All Errors
Never swallow async or mutation errors silently:

```typescript
// CORRECT: Always surfaces mutation errors to the user via toast/banner
const [createItem, { loading }] = useCreateItemMutation({
  onCompleted: () => {
    toast.success({ title: 'Item successfully created' });
  },
  onError: (error) => {
    console.error('createItem failed:', error);
    toast.error({ title: 'Failed to create item', description: error.message });
  },
});

// WRONG: Error silently logged to console while user waits indefinitely
const [createItem] = useCreateItemMutation({
  onError: (err) => console.error(err),
});
```

### 3. Reusable Error State Component
```typescript
interface ErrorStateProps {
  error: Error;
  onRetry?: () => void;
  title?: string;
}

export const ErrorState = ({ error, onRetry, title = 'Something went wrong' }: ErrorStateProps) => (
  <div role="alert" className="error-state p-6 text-center border border-red-200 rounded-lg">
    <h3 className="text-lg font-semibold text-red-800">{title}</h3>
    <p className="text-sm text-red-600 mt-1">{error.message}</p>
    {onRetry && (
      <button
        onClick={onRetry}
        className="mt-4 px-4 py-2 bg-red-600 text-white rounded hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-red-500"
      >
        Try Again
      </button>
    )}
  </div>
);
```

### 4. Async Button States & Trigger Disabling
Always disable triggers and show loading feedback during async operations to prevent duplicate submissions:

```tsx
// CORRECT: Disabled and shows loading state during submission
<button
  type="submit"
  disabled={isSubmitting || !isValid}
  aria-busy={isSubmitting}
  className="btn-primary"
>
  {isSubmitting ? <Spinner className="mr-2" /> : null}
  {isSubmitting ? 'Submitting...' : 'Submit'}
</button>
```

### 5. Contextual Empty States
```tsx
export function EmptyState({
  icon,
  title,
  description,
  action,
}: {
  icon: string;
  title: string;
  description: string;
  action?: { label: string; onClick: () => void };
}) {
  return (
    <div className="empty-state text-center py-12">
      <span className="icon text-4xl">{icon}</span>
      <h3 className="mt-2 text-lg font-medium text-gray-900">{title}</h3>
      <p className="mt-1 text-sm text-gray-500">{description}</p>
      {action && (
        <button onClick={action.onClick} className="mt-4 btn-primary">
          {action.label}
        </button>
      )}
    </div>
  );
}
```

---

## Part 2: 12 Battle-Tested UI Component Recipes

### Recipe 1: Accessible Modal / Dialog
Uses native `<dialog>` or React Portals with focus trapping and ESC-key dismiss:

```tsx
import React, { useEffect, useRef } from 'react';
import { createPortal } from 'react-dom';

interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  title: string;
  children: React.ReactNode;
}

export function Modal({ isOpen, onClose, title, children }: ModalProps) {
  const dialogRef = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    if (!dialog) return;

    if (isOpen) {
      if (!dialog.open) dialog.showModal();
    } else {
      if (dialog.open) dialog.close();
    }
  }, [isOpen]);

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && isOpen) onClose();
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onClose]);

  if (!isOpen) return null;

  return createPortal(
    <dialog
      ref={dialogRef}
      className="backdrop:bg-black/50 p-6 rounded-xl shadow-2xl max-w-lg w-full"
      onClose={onClose}
    >
      <div className="flex justify-between items-center mb-4">
        <h2 className="text-xl font-bold">{title}</h2>
        <button onClick={onClose} aria-label="Close dialog" className="text-gray-500 hover:text-gray-800">
          ✕
        </button>
      </div>
      <div>{children}</div>
    </dialog>,
    document.body
  );
}
```

### Recipe 2: Slide-Out Drawer / Sheet
```tsx
export function Drawer({
  isOpen,
  onClose,
  title,
  children,
}: {
  isOpen: boolean;
  onClose: () => void;
  title: string;
  children: React.ReactNode;
}) {
  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end">
      <div className="fixed inset-0 bg-black/40 transition-opacity" onClick={onClose} />
      <div className="relative z-10 w-96 bg-white h-full shadow-xl flex flex-col p-6 animate-in slide-in-from-right">
        <div className="flex justify-between items-center mb-6">
          <h3 className="font-semibold text-lg">{title}</h3>
          <button onClick={onClose} aria-label="Close drawer">✕</button>
        </div>
        <div className="flex-1 overflow-y-auto">{children}</div>
      </div>
    </div>
  );
}
```

### Recipe 3: Toast Notification Manager
```tsx
import { useState, createContext, useContext, useCallback } from 'react';

type Toast = { id: string; message: string; type: 'success' | 'error' | 'info' };

const ToastContext = createContext<{ addToast: (msg: string, type?: Toast['type']) => void } | null>(null);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([]);

  const addToast = useCallback((message: string, type: Toast['type'] = 'info') => {
    const id = Math.random().toString(36).substring(2, 9);
    setToasts((prev) => [...prev, { id, message, type }]);
    setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 4000);
  }, []);

  return (
    <ToastContext.Provider value={{ addToast }}>
      {children}
      <div className="fixed bottom-4 right-4 z-50 flex flex-col gap-2">
        {toasts.map((t) => (
          <div
            key={t.id}
            role="status"
            className={`px-4 py-3 rounded-lg shadow-md text-white text-sm ${
              t.type === 'error' ? 'bg-red-600' : t.type === 'success' ? 'bg-green-600' : 'bg-gray-800'
            }`}
          >
            {t.message}
          </div>
        ))}
      </div>
    </ToastContext.Provider>
  );
}

export const useToast = () => {
  const context = useContext(ToastContext);
  if (!context) throw new Error('useToast must be used within ToastProvider');
  return context;
};
```

### Recipe 4: Dropdown / Action Menu
```tsx
export function DropdownMenu({
  trigger,
  items,
}: {
  trigger: React.ReactNode;
  items: Array<{ label: string; onClick: () => void }>;
}) {
  const [isOpen, setIsOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setIsOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  return (
    <div ref={menuRef} className="relative inline-block text-left">
      <div onClick={() => setIsOpen((prev) => !prev)}>{trigger}</div>
      {isOpen && (
        <div role="menu" className="absolute right-0 mt-2 w-48 rounded-md shadow-lg bg-white ring-1 ring-black ring-opacity-5 z-20 py-1">
          {items.map((item, idx) => (
            <button
              key={idx}
              role="menuitem"
              onClick={() => {
                item.onClick();
                setIsOpen(false);
              }}
              className="block w-full text-left px-4 py-2 text-sm text-gray-700 hover:bg-gray-100"
            >
              {item.label}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
```

### Recipe 5: Accessible Tabs with Roving Focus
```tsx
export function TabsComponent({
  tabs,
}: {
  tabs: Array<{ id: string; label: string; content: React.ReactNode }>;
}) {
  const [activeId, setActiveId] = useState(tabs[0]?.id);

  return (
    <div>
      <div role="tablist" className="flex border-b border-gray-200 gap-4">
        {tabs.map((tab) => {
          const isSelected = activeId === tab.id;
          return (
            <button
              key={tab.id}
              role="tab"
              aria-selected={isSelected}
              onClick={() => setActiveId(tab.id)}
              className={`py-2 px-4 text-sm font-medium border-b-2 -mb-px transition-colors ${
                isSelected ? 'border-blue-600 text-blue-600' : 'border-transparent text-gray-500 hover:text-gray-700'
              }`}
            >
              {tab.label}
            </button>
          );
        })}
      </div>
      <div className="py-4">
        {tabs.find((t) => t.id === activeId)?.content}
      </div>
    </div>
  );
}
```

### Recipe 6: Collapsible Accordion
```tsx
export function AccordionItem({
  title,
  children,
  defaultOpen = false,
}: {
  title: string;
  children: React.ReactNode;
  defaultOpen?: boolean;
}) {
  const [isOpen, setIsOpen] = useState(defaultOpen);

  return (
    <div className="border-b border-gray-200">
      <button
        onClick={() => setIsOpen(!isOpen)}
        aria-expanded={isOpen}
        className="flex justify-between w-full py-4 text-left font-medium text-gray-900"
      >
        <span>{title}</span>
        <span className={`transform transition-transform ${isOpen ? 'rotate-180' : ''}`}>▼</span>
      </button>
      {isOpen && <div className="pb-4 text-gray-600">{children}</div>}
    </div>
  );
}
```

### Recipe 7: Generic Data Table
```tsx
export type ColumnDef<T> = {
  header: string;
  accessor: (item: T) => React.ReactNode;
};

export function DataTable<T>({
  data,
  columns,
  keyExtractor,
}: {
  data: T[];
  columns: ColumnDef<T>[];
  keyExtractor: (item: T) => string | number;
}) {
  return (
    <div className="overflow-x-auto border border-gray-200 rounded-lg">
      <table className="min-w-full divide-y divide-gray-200 text-sm">
        <thead className="bg-gray-50">
          <tr>
            {columns.map((col, idx) => (
              <th key={idx} className="px-6 py-3 text-left font-semibold text-gray-700">
                {col.header}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-gray-200 bg-white">
          {data.map((item) => (
            <tr key={keyExtractor(item)} className="hover:bg-gray-50">
              {columns.map((col, idx) => (
                <td key={idx} className="px-6 py-4 text-gray-800">
                  {col.accessor(item)}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
```

### Recipe 8: Infinite Scroll Sentinel Hook
```tsx
export function useInfiniteSentinel(onIntersect: () => void, enabled = true) {
  const sentinelRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!enabled) return;
    const observer = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) {
        onIntersect();
      }
    });

    const el = sentinelRef.current;
    if (el) observer.observe(el);
    return () => {
      if (el) observer.unobserve(el);
    };
  }, [onIntersect, enabled]);

  return sentinelRef;
}
```

### Recipe 9: Command Palette (`Cmd+K`)
```tsx
export function CommandPalette({
  isOpen,
  onClose,
  items,
}: {
  isOpen: boolean;
  onClose: () => void;
  items: Array<{ id: string; label: string; action: () => void }>;
}) {
  const [query, setQuery] = useState('');

  const filtered = items.filter((i) => i.label.toLowerCase().includes(query.toLowerCase()));

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex items-start justify-center pt-20 bg-black/40">
      <div className="w-full max-w-xl bg-white rounded-xl shadow-2xl overflow-hidden">
        <div className="p-4 border-b border-gray-200 flex items-center">
          <input
            autoFocus
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Type a command or search..."
            className="w-full outline-none text-base"
          />
          <button onClick={onClose} className="text-sm text-gray-400">ESC</button>
        </div>
        <div className="max-h-80 overflow-y-auto p-2">
          {filtered.length === 0 ? (
            <p className="p-4 text-sm text-gray-500 text-center">No matching commands.</p>
          ) : (
            filtered.map((item) => (
              <button
                key={item.id}
                onClick={() => {
                  item.action();
                  onClose();
                }}
                className="w-full text-left px-3 py-2 text-sm rounded hover:bg-blue-50 hover:text-blue-700"
              >
                {item.label}
              </button>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
```

### Recipe 10: Tooltip with Hover & Keyboard Focus
```tsx
export function Tooltip({ text, children }: { text: string; children: React.ReactNode }) {
  const [visible, setVisible] = useState(false);

  return (
    <div
      className="relative inline-block"
      onMouseEnter={() => setVisible(true)}
      onMouseLeave={() => setVisible(false)}
      onFocus={() => setVisible(true)}
      onBlur={() => setVisible(false)}
    >
      {children}
      {visible && (
        <div
          role="tooltip"
          className="absolute bottom-full left-1/2 -translate-x-1/2 mb-2 px-2 py-1 text-xs text-white bg-gray-900 rounded shadow-md whitespace-nowrap z-30"
        >
          {text}
        </div>
      )}
    </div>
  );
}
```

### Recipe 11: Segmented Control
```tsx
export function SegmentedControl<T extends string>({
  options,
  value,
  onChange,
}: {
  options: Array<{ value: T; label: string }>;
  value: T;
  onChange: (val: T) => void;
}) {
  return (
    <div role="radiogroup" className="inline-flex p-1 bg-gray-100 rounded-lg">
      {options.map((opt) => {
        const isSelected = value === opt.value;
        return (
          <button
            key={opt.value}
            role="radio"
            aria-checked={isSelected}
            onClick={() => onChange(opt.value)}
            className={`px-3 py-1.5 text-xs font-medium rounded-md transition-all ${
              isSelected ? 'bg-white shadow text-gray-900' : 'text-gray-600 hover:text-gray-900'
            }`}
          >
            {opt.label}
          </button>
        );
      })}
    </div>
  );
}
```

### Recipe 12: Skeleton Layout Shimmer
```tsx
export function Skeleton({ className = 'h-4 w-full' }: { className?: string }) {
  return (
    <div
      className={`animate-pulse bg-gray-200 rounded ${className}`}
      aria-hidden="true"
    />
  );
}

export function CardSkeleton() {
  return (
    <div className="p-4 border rounded-lg space-y-3">
      <Skeleton className="h-40 w-full rounded-md" />
      <Skeleton className="h-6 w-3/4" />
      <Skeleton className="h-4 w-1/2" />
    </div>
  );
}
```
