---
type: preference
topic: design
status: active
scope: context-dependent
applies_when: [frontend-surface]
updated: 2026-10-19
---

# Two-layer token architecture (Base contract vs Project theme)

Separate the design token system in every frontend app into two distinct layers:

1. **Layer 1: Universal Base Contract (`tokens.css` / base tokens)**
   - Houses framework-neutral scales and semantic variable names: standard layout dimensions (`--topbar-height`, `--sidebar-width`), 4px spacing scale (`--spacing-xs` to `--spacing-xl`), border radii (`--radius-sm` to `--radius-pill`), semantic surface/text slots (`--color-card-bg`, `--color-text`, `--color-border`), status badge colors, and the `[data-theme="dark"]` inversion block.
   - Scaffolds once at project creation from Arsenal's master template (`library/skills/design/assets/tokens/tokens.template.css`) via `/project-plan` Phase 1.75 or the `design` skill.
   - Never contains hardcoded brand colors, client-specific palettes, or domain fonts.

2. **Layer 2: Project Brand Theme (`theme.css` / Tailwind `@theme`)**
   - Owned 100% by the consuming application repo.
   - Defines the project's specific brand hues (`--color-primary`, `--color-sidebar-bg`), custom web fonts (`--font-sans`), and app-specific overrides (e.g. Don-Saldo's accounting rebrand or Jobernaut's indigo palette).
   - Arsenal deploy/sync commands never overwrite a project's local theme file.

Shared components (profile switchers, footers, tables) reference only Layer 1 semantic slots (`var(--color-card-bg)`, `var(--radius-md)`), ensuring identical physical proportions and instant dark-mode compatibility across both Python/Jinja2 and React/Tailwind stacks without restricting brand identity.
