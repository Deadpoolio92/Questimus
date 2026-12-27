# /design — user-scroll-optimization mode

**Mode:** scroll-driven landing page in real HTML on this mode's engine. Build output: brief, page grammar, journey map, feeling curve with one engineered peak, scroll score, signature move, encoded assets, one real HTML page on a token-driven design floor, plus a screenshot strip proving every scroll position — plan and grammar first, engine build, verify.

## When to use

"Design a scroll-driven website…" and "Design a website optimized for user scroll…", plus "scrollytelling", "scroll animation site", "Apple-style landing page", "interactive landing page".

## What this is not

Not "generate a flythrough and drop text on it": one device over a whole page — claymation diorama, centred copy, `01 / 06` counter. Four rules are the spine of this mode; the full ship-blocker list (bans) lives in `references/user-scroll-optimization/taste.md`:

1. **Variety is the product.** At least four device families, never the same device twice in a row. `references/user-scroll-optimization/devices.md`.
2. **The world is photographic unless the brand is genuinely illustrated.** Soft matte low-poly clay diorama is banned as a default. `references/user-scroll-optimization/worlds.md`.
3. **No continuous chain.** An unbroken camera flight is the most expensive, most fragile thing you can build, and it exists only to hide cuts between scenes. Vary the device instead and the cut disappears for free. Chain only when the brief is literally "one continuous journey." `references/user-scroll-optimization/worldflight.md`.
4. **A different world is not a different page.** The device kit varies how a page looks; structure is a separate axis, decided deliberately or every build inherits the same skeleton. `references/user-scroll-optimization/uniqueness.md`.

## Step 0: The brief and creative authority

**Establish the brief before generating anything.** Reuse provided answers and assets. Under explicit creative delegation ("use your judgment") write a brief marked `Self-authored under explicit creative delegation`, covering the eight topics below — evidence vs assumptions labelled, never inventing user quotations.

Otherwise interview for the missing decisions, in one pass:

1. **Vibe in three to five words** + up to three references (not "sites you like").
2. **The scroll journey, section by section, in their words.**
3. **The energy curve** — where calm, where intense.
4. **How should someone feel, stage by stage — and the ONE moment they should remember?**
5. **One thing this site should do that no site they have seen does** — the signature-move seed.
6. **How far from premium-minimal?** The range is in `references/user-scroll-optimization/uniqueness.md` §5.
7. **One unbroken world or distinct scenes?** The biggest structural fork — their call: worldflight (`references/user-scroll-optimization/worldflight.md`) or scenes and cuts.
8. **What assets do they already have?** Footage, photos, product shots, a brand kit.

Write their answers into `<workspace>/builds/<name>/BRIEF.md` in their words, before planning anything: the eight topics; the feeling curve (one line per act: emotion, then what causes it); the peak (a sentence a visitor would say to a friend, plus its act); the tell-someone sentence ("It's the site where ___"); and authored silence, so verification can tell it from dead scroll. Spec: `feel.md`. Human unreachable? Write it yourself, mark it `Self-authored, not interviewed`, and say so in the final report.

## Bootstrap

Do it once, after the interview, before Step 1.

**Run the preflight rather than checking by hand** — it knows the failure modes that surface later as misleading errors (chiefly a stripped ffmpeg whose missing filters read as syntax errors):

```bash
node <this skill's own deployed folder>/scripts/user-scroll-optimization/doctor.mjs
```

It reports node, an ffmpeg build, playwright, Chrome, and resolved workspace; required failures exit non-zero.

**The workspace is resolved, never assumed:**

```bash
node <this skill's own deployed folder>/scripts/user-scroll-optimization/workspace.mjs --ensure
```

First hit wins: 1) `SCROLL_HOME`; 2) nearest `.scroll-workspace.json` walking up from cwd (`{ "workspace": "..." }`); 3) `<project root>/scroll-workspace` (root = nearest ancestor with `.git`). Builds at `<workspace>/builds/<name>/`; registry `<workspace>/FINGERPRINTS.md` (starts empty — nothing to clear). Read a brand kit if one exists; a brand banning invented numbers means no stat counters.

Copy `<this skill's own deployed folder>/assets/user-scroll-optimization/engine/scroll-engine.js` and `scroll-engine.css` into the build folder; mount with `UserScroll.mount(document.body)`. The engine is the mechanism — never edit it per project. Theme it with tokens; write your own markup.

## Step 1: The brief, journey first

The subject is the user's to state — ask it open, never as a fabricated industry list. Step 0 covered vibe, sequence, energy, range — don't re-ask. Ask only: **what this is and who it is for**; **what the visitor must believe by the end** (one sentence); **what the visitor does next** (one action, one label); **what they already have**; **art direction** (worlds in `references/user-scroll-optimization/worlds.md` — they may go their own way).

Then write the **journey** before anything else — four to seven beats, each a shift in what the visitor knows or feels (Recognition · Tension · Turn · Substance · Range · Commitment). Beats are the spine; a section that serves no beat is cut, however nice the shot. Resolve the journey before generating assets.

## Step 2: Grammar, gate, then score

Full detail: `references/user-scroll-optimization/uniqueness.md`.

**Grammar.** Start with the eight defined grammars; a new one must describe a different structure end to end — a label alone earns no credit. Filmic one-shot is what the first four builds all used — choosing it again means saying in the report why the other seven lost.

**Signature move.** One bespoke interaction that lives on this site alone, coded in the page — not a parameter change to a kit device. Interview question 5 is the seed.

**Fingerprint gate.** The planned build must differ from **every** row in `<workspace>/FINGERPRINTS.md` on at least 4 of 6 dimensions: grammar, nav treatment, hero device, act sequence, close, signature move. If it fails, change the plan, not the log.

**Feeling curve, then score.** One line per act: the emotion, then what causes it. Curve first, acts second — a device chosen before the feeling is a device looking for a reason. Adjacent acts with the same feeling: one is filler — cut it here. Name the peak in the same pass, largest span on the page: `references/user-scroll-optimization/feel.md`. Then table each beat (beat, device, why); the filmic shape pairs Recognition→`scrub`, Tension→`pin`+kinetic, Turn→`reveal`, Substance→`scrub` macro, Range→`pan`, Commitment→`pin`+pointer — reading *why* each fits is what makes it a score, and that shape fits one grammar only, so read your grammar's leans-on and bans first.

Checks before you build: grammar's bans hold; four or more device families, none twice in a row; at most two `scrub` acts; no adjacent acts share a feeling; the peak's span largest, preceded by quiet; every act earns its span (8–14vh pacing reference, **not** a quota); stay out of the 6–7 acts / 13.6–13.8vh band (now a fingerprint dimension).

## Step 3: Generate the assets

Pipeline, scaffolds, model notes: `references/user-scroll-optimization/assets.md`. Stills go through this mode's image client (`scripts/provider.py`, `DESIGN_*` env — see assets.md); clips are bring-your-own footage or a video tool of your choice. Encode for scrubbing, never sparse:

```powershell
pwsh <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.ps1 out/01.mp4 assets/01.mp4
```

```bash
bash <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.sh out/01.mp4 assets/01-m.mp4 mobile
```

Premium vs generated: **one style preamble, reused verbatim in every prompt** (never paraphrased — it makes separate images look like one shoot); **look at every asset before using it**; **dense GOP** (a normal web encode plays perfectly and scrubs like mud); **layer the hero** — planes at different scroll rates, product between mid and foreground. Recipe and traps under `parallax`: `references/user-scroll-optimization/devices.md`.

## Step 4: Build the page

Real HTML: real `<h1>`, `<p>`, links, reading order. The engine reads `data-sc-*` attributes off your markup and drives them from a single scroll value on a single rAF loop; it never generates DOM.

Start from `<this skill's own deployed folder>/assets/user-scroll-optimization/template.html`. Device patterns: `references/user-scroll-optimization/devices.md`. Spacing, type, depth, colour: `references/user-scroll-optimization/taste.md` (the token floor) — read before writing markup, not after.

Before the hero or its assets: `references/user-scroll-optimization/hero-depth.md` — dimensional layering is a baseline: independently moving background, subject, foreground and atmospheric planes; a beautiful single background with text fades is not a hero. Also `references/user-scroll-optimization/approved-collection.md` before planning: real brand research, layer contracts, distinct navigation and endings, mobile art direction — principles and examples, not a skeleton.

## Step 5: Verify by scrolling it

Not optional. A scroll page has no single state — the failures live between the frames you looked at. Full procedure: `references/user-scroll-optimization/verify.md`.

```bash
cd <build project> && npm i playwright-core     # once — resolves from the BUILD project
node <this skill's own deployed folder>/scripts/user-scroll-optimization/serve.mjs --root . --port 4500 &
node <this skill's own deployed folder>/scripts/user-scroll-optimization/shoot.mjs --url http://localhost:4500 --out lab/shots
node <this skill's own deployed folder>/scripts/user-scroll-optimization/shoot.mjs --url http://localhost:4500 --out lab/mobile --width 390 --height 844
node <this skill's own deployed folder>/scripts/user-scroll-optimization/shoot.mjs --url http://localhost:4500 --out lab/reduced --reduced-motion
```

The harness walks each act at six positions, waits for scrub video to settle, and reports **dead scroll**, **cues that never reach full opacity**, and **contrast on the composited page** at the brightest frame under each line, on a contact sheet. Final-source and deployment checks: `approved-collection.md` §7; native pointer lock/capture disabled everywhere.

Then the part the harness cannot: **read `sheet.png`** — it proves a clip advances, not that the composition is good. Tab for focus order. **Feel check** (`feel.md` §6): scroll cold, one word per act, diff against BRIEF.md's curve — where they disagree the page is wrong, not the brief.

**A green run does not cover a real phone.** Headless Chrome cannot reproduce a phone's decoder, autoplay policy, Low Power Mode, or touch scrolling — mobile is authored throughout (portrait clips, touch-tuned lerp, grown tap targets — see assets.md, verify.md). When a mobile defect is reported, deploy `device-diag.html` (from `assets/user-scroll-optimization/`) beside the site on the **first** round and let the device answer. Fix and reshoot; report what you verified and what you did not.

## Output

The build folder, including `BRIEF.md`, then a short report: grammar and why the other seven lost, signature move, fingerprint gate result per row, journey, curve and peak, feel-check diff and changes, what you generated, verified with screenshots, could not verify, and whether the brief was self-authored. Give the local URL. Keep it brief; the page is the deliverable.

Then append the build's row to `<workspace>/FINGERPRINTS.md`.
