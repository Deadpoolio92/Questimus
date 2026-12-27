# React UI Patterns & State Architecture Guide

> Extracted from `react-ui-patterns`: Principles and decision frameworks for loading states, error handling, button states, and empty states.

---

## 1. Core Principles

1. **Never show stale or flashing UI:** Loading spinners should only appear when there is genuinely no data to display.
2. **Always surface errors:** Users must always know when an operation has failed and receive actionable feedback.
3. **Optimistic updates:** Update the interface immediately for predictable actions; roll back on failure.
4. **Progressive disclosure:** Reveal data incrementally as it streams or becomes available.
5. **Graceful degradation:** Partial or cached data is always superior to a blank error screen.

---

## 2. Loading State Patterns

### The Golden Rule
**Show loading indicator ONLY when there is no data to display.**
- Background revalidations, search debounces, and incremental page fetches should preserve existing content.
- See code recipes in `recipes.md` for proper query state handling.

### Loading State Decision Tree

```
Is there an error?
  → Yes: Show error state with retry option
  → No: Continue

Is it loading AND we have no data?
  → Yes: Show loading indicator (spinner/skeleton)
  → No: Continue

Do we have data?
  → Yes, with items: Show the data
  → Yes, but empty: Show empty state
  → No: Show loading fallback
```

### Skeleton vs Spinner Selection

| Use Skeleton When | Use Spinner When |
|---|---|
| Known layout shape (feed, card grid, table) | Unknown or highly variable content shape |
| Initial page and route loading | Modal actions and button submissions |
| Above-the-fold content placeholders | Inline or transient operations |

---

## 3. Error Handling Hierarchy

```
1. Inline Field Error      → Form validation errors (placed next to input)
2. Toast Notification      → Recoverable errors, background sync failures
3. Error Banner / Alert    → Page-level errors, partial data still viewable
4. Full Screen Boundary    → Unrecoverable crashes, fatal system failures
```

### Error Handling Rules
- **CRITICAL:** Never swallow errors silently in catch blocks or mutation callbacks.
- **Provide Actionable Recovery:** Every error state must provide a retry callback (`refetch` or form resubmission).

---

## 4. Button & Trigger State Patterns

### Disable During Async Operations
- **CRITICAL:** Always disable submission buttons and action triggers during ongoing async mutations to prevent race conditions and duplicate entries.
- Set `aria-busy="true"` and display an inline spinner or loading label.
- Keep the button's layout dimensions fixed so the addition of a spinner does not cause layout shift.

---

## 5. Empty States

Every collection, table, or list component MUST define an explicit empty state:
- **Zero-data State:** Explains why the view is empty and provides a clear call to action ("Create your first project").
- **No-results State:** When search filters return zero items, display a helpful reset action ("No matches found for your filter. Clear filters").

---

## 6. Pre-Ship UI Verification Checklist

Before finalizing any UI component:

### UI States
- [ ] Error state handled and visibly surfaced to the user.
- [ ] Loading indicator shown only when no data exists (no flicker on refetch).
- [ ] Explicit empty state provided for lists and collections.
- [ ] Action triggers and buttons disabled during async operations.
- [ ] Button displays progress/loading indicator without layout shift.

### Data & Feedback
- [ ] All mutations have an explicit `onError` handler.
- [ ] Success and error toast/banner notifications confirm user actions.
- [ ] Keyboard navigation and ARIA attributes validated (`aria-busy`, `role="alert"`).
