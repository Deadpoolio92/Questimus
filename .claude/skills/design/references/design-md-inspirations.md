# DESIGN.md inspiration catalog — 73 brands (VoltAgent)

> **Display-only reference — read on demand, never fetch.** Every URL in this
> file is a pointer for a human browsing [getdesign.md](https://getdesign.md/)
> or the source repos. This skill makes no HTTP calls to any of them (global
> rule 6: reference docs are for humans, not for HTTP calls).

Merged from two VoltAgent collections: `awesome-claude-design` (Claude Design
framing) and `awesome-design-md` (general-agent brand analysis, incl. the
Retro Web nostalgia series). Same publisher, same upstream `getdesign.md`
pages, ~90% overlapping catalogs — one union list of 73 brands below; the two
usage workflows are kept as separate sections.

## What is DESIGN.md?

[`DESIGN.md`](https://stitch.withgoogle.com/docs/design-md/overview/) is a concept introduced by Google Stitch and built into a real collection by [getdesign.md](https://getdesign.md/what-is-design-md): a single plain-text markdown file that describes a brand's visual language in a format AI agents can act on. No Figma exports, no JSON schemas, no special tooling — drop it into your project root and any AI coding agent or Google Stitch instantly understands how your UI should look.

> Keep **token, rule, and rationale in the same file**. A Figma export tells you *what* to use but skips *why*. A brand guideline PDF talks to humans but is too loose for an agent. `DESIGN.md` sits in the middle — specific enough to act on, carrying the *why* so an agent stays on-system when it hits a case the file never covered.

| File | Who reads it | What it defines |
| --- | --- | --- |
| `AGENTS.md` | Coding agents | How to build the project |
| `DESIGN.md` | Design agents (Claude Design, Stitch …) | How the project should look and feel |

You can also [request a DESIGN.md](https://getdesign.md/request) for a specific website, including private requests.

## The catalog (73 brands, by category)

68 of the 73 brands appear in both source collections identically; the 5 marked **(†)** come from the brand-analysis collection only. Several entries upstream carry a longer analyzed description (e.g. Runway, Sanity, Starbucks, HP) than the base catalog — browse the source repo for those.

**AI & LLM Platforms** (12): Claude, Cohere, ElevenLabs, Minimax, Mistral AI, Ollama, OpenCode AI, Replicate, Runway (RunwayML), Together AI, VoltAgent, xAI

**Developer Tools & IDEs** (7): Cursor, Expo, Lovable, Raycast, Superhuman, Vercel, Warp

**Backend, Database & DevOps** (8): ClickHouse, Composio, HashiCorp, MongoDB, PostHog, Sanity, Sentry, Supabase

**Productivity & SaaS** (7): Cal.com, Intercom, Linear, Mintlify, Notion, Resend, Zapier

**Design & Creative Tools** (6): Airtable, Clay, Figma, Framer, Miro, Webflow

**Fintech & Crypto** (7): Binance, Coinbase, Kraken, Mastercard, Revolut, Stripe, Wise

**E-commerce & Retail** (5): Airbnb, Meta, Nike, Shopify, Starbucks **(†)**

**Media & Consumer Tech** (12): Apple, HP **(†)**, IBM, NVIDIA, Pinterest, PlayStation, SpaceX, Spotify, The Verge, Uber, Vodafone, WIRED

**Automotive** (7): BMW, BMW M **(†)**, Bugatti, Ferrari, Lamborghini, Renault, Tesla

**Retro Web · DESIGN.md Nostalgia** (2) — period-accurate vintage UI extracted from the 1990s/2000s web: Dell (1996) **(†)**, Nintendo.com (2001) **(†)**

Each brand's page is at `https://getdesign.md/{brand}/design-md` (e.g. `https://getdesign.md/stripe/design-md`) — browse the full list on the [source repo](https://github.com/VoltAgent/awesome-claude-design) for direct links.

## The 9 sections every DESIGN.md follows

Follows the [Stitch DESIGN.md format](https://stitch.withgoogle.com/docs/design-md/specification/) with extended sections:

| # | Section | What it captures |
| --- | --- | --- |
| 1 | Visual Theme & Atmosphere | Mood, density, design philosophy |
| 2 | Color Palette & Roles | Semantic name + hex + functional role |
| 3 | Typography Rules | Font families, full hierarchy table |
| 4 | Component Stylings | Buttons, cards, inputs, navigation with states |
| 5 | Layout Principles | Spacing scale, grid, whitespace philosophy |
| 6 | Depth & Elevation | Shadow system, surface hierarchy |
| 7 | Do's and Don'ts | Design guardrails and anti-patterns |
| 8 | Responsive Behavior | Breakpoints, touch targets, collapsing strategy |
| 9 | Agent Prompt Guide | Quick color reference, ready-to-use prompts |

In the Claude Design workflow, Claude reads these sections to drive the scaffold: §2 → CSS variables with semantic names, §3 → type scale + Google Fonts fallbacks for proprietary fonts, §7 → guardrails respected on every new screen, §9 → reusable prompts embedded into the generated `SKILL.md`.

Each upstream site package also includes `preview.html` and `preview-dark.html` (visual catalogs of color swatches, type scale, buttons, cards, in light and dark surfaces); the Claude Design scaffold instead produces `preview/` cards and a working UI kit (see Workflow A).

## How to use — two workflows

### Workflow A — Claude Design (upload → scaffold)

[Claude Design](https://claude.ai/design) is Anthropic's design-focused workspace: instead of one-off screens in a chat window, it holds a persistent **design system** for your project — tokens, components, and preview assets you can actually ship. Upload any `DESIGN.md` and it scaffolds a full design system (colors, type, components, preview cards, and a working UI kit) in a single shot — skip the blank-page design brief.

1. Pick a brand from the catalog above, inspect its preview page, download its `DESIGN.md`.
2. Open Claude Design in a browser:
   - **Option A — start from a design system**: Create new design system → upload the `DESIGN.md` under Add assets.
   - **Option B — start from a prototype**: create a new prototype, attach the `DESIGN.md`, type "Create a design system from this DESIGN.md".

Claude produces a full starter package: `README.md` (brand context/voice/visual foundations), `colors_and_type.css`, Google Fonts substitutes for proprietary fonts, `preview/` cards, a working UI kit, and a portable `SKILL.md`.

Tips for better output:

- Start in a fresh project — Claude Design anchors the system to the project it was scaffolded in; mixing brands mid-project muddles the tokens.
- Keep asking for screens once scaffolded — they stay on-brand automatically.
- Request variants (light/dark, compact/comfortable, marketing/app) — Claude branches cleanly from the base tokens.
- Export the `SKILL.md` to re-summon the same aesthetic in future projects without re-uploading.

### Workflow B — any AI coding agent (copy → prompt)

Copy a site's `DESIGN.md` into your project root, tell your AI agent "build me a page that looks like this," and generate high-quality UI that stays visually consistent with the design language — analyzed patterns, tokens, and rules, not surface-level outputs. In this skill's own flow that slots into the Consult phase: a catalog brand can seed the `design/DESIGN.md` that Consult writes before any screen is designed.

## Attribution & license

Both collections are by [VoltAgent](https://github.com/VoltAgent), MIT licensed. Disclaimers from both sources, verbatim:

> Repo is MIT licensed. The `DESIGN.md` files are curated starting points inspired by publicly observable design patterns — not official design systems, not affiliated with or endorsed by the named companies. All trademarks/brand names/logos belong to their respective owners. Use as inspiration for an original system rather than a 1:1 clone; users are responsible for their own downstream trademark/copyright/brand-usage compliance.

> MIT License. Curated collection of design system documents extracted from public websites, provided "as is" without warranty. Extracted tokens represent publicly visible CSS values; no claim of ownership over any site's visual identity.
