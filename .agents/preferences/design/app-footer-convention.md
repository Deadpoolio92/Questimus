---
type: preference
topic: design
status: active
scope: context-dependent
applies_when: [frontend-surface]
updated: 2026-10-19
---

# Application footer layout & versioning convention

Starting point for footers in internal tools, SaaS dashboards, and portal surfaces:

## Layout & Styling

- Single compact row anchored to the page bottom, styled with `color: var(--color-text-muted); font-size: var(--font-size-xs); border-top: 1px solid var(--color-border-subtle);`.
- Spacing uses `--spacing-md` padding on desktop; stacks vertically or centers on mobile viewports (<640px).

## Content Elements

1. **Version Number:** Displays the active semantic version (e.g. `v2.18.0`), wired directly to the project's canonical `VERSION` file per [Canonical version field](../git-commits/canonical-version-field.md). Clicking the version links to the project's changelog or release modal.
2. **Build / Commit Metadata:** Displays the short git commit hash (e.g. `#a1b2c3d`) or build timestamp in staging, development, or diagnostic builds.
3. **Environment Tag:** Visible badge if running in demo mode or sandbox (e.g. `Demo mode — synthetic data`).
4. **Attribution:** Copyright line and company entity name.
