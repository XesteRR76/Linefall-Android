# Noctis — Firefox Dark Mode Extension (Design Spec)

## Intent & Problem Statement
Standard dark-mode extensions (notably Dark Reader) degrade everyday sites in three recurring ways:
1. **Muddy / broken modern SPAs (e.g., Avito):** cards, price tags, muted metadata, colored CTAs, SVG icons, gradients, and dynamically appended listings lose visual hierarchy, shift hues awkwardly, or flash bright white.
2. **Broken table-heavy & legacy portals (e.g., eSchool.center):** nested tables lose crisp borders, colored grade badges become unreadable or radioactive, legacy inline styles survive untouched, white-box icons glare, and same-origin `<iframe>`s stay blinding white.
3. **Breaking native dark themes (e.g., ChatGPT):** extensions double-darken or invert sites that already ship polished native dark themes, or fail to react when a site toggles light/dark dynamically.

## Visual Direction
Default palette (`graphite`) mirrors the calm, crisp cool-graphite layered aesthetic inspired by Antigravity:
- Canvas: `#0E1116`
- Surface / Card: `#151921`
- Elevated / Input / Hover: `#1C222D`
- Subtle border: `#2C3444` (with `>= 3:1` active/focus rings where required)
- Primary text: `#E6EAF2`
- Secondary text: `#9BA5B6`
- Accent: `#68A4FF` (restrained, single accent)

Additional built-in presets: `oled`, `charcoal`, `slate-warm`, `midnight`.

## Core Architecture (Zero Dependencies, Firefox MV3)
- `manifest.json`: MV3, `background.scripts` event page, `browser_specific_settings.gecko` (`strict_min_version: "140.0"`, `data_collection_permissions.required: ["none"]`), `storage`, `tabs`, `activeTab`, `alarms`, `scripting`, `<all_urls>`, `Alt+Shift+D` command.
- `src/defaults.js`: Presets, default config, site rule matching, safe validation for import/export.
- `src/color-engine.js`: Self-contained CSS color parser (`hex`, `rgb/a`, `hsl/a`, `hwb`, `lab/lch`, `oklab/oklch`, `color(srgb ...)`, named colors, `transparent`), OKLab/OKLCH perceptual conversion with hue-preserving chroma-reduction gamut mapping, WCAG contrast math, layered surface/text/border/gradient/shadow transforms, and contrast-paired button/badge foreground selection.
- `src/native-dark-detector.js`: Multi-signal native dark mode detector combining `color-scheme`, theme markers, and **composited multi-point visual luminance sampling** (`elementsFromPoint` + large layout containers + text polarity). Reacts dynamically to attribute/media/URL changes and caches per-domain verdicts in `storage.local` to eliminate startup flicker on known-dark sites.
- `src/content.js`: `document_start` engine running across `all_frames: true` and open Shadow DOM:
  - Early pre-paint dark veil (skipped immediately when domain is cached as `native-dark`, excluded, or disabled).
  - Phase 1: Readable stylesheet & CSS custom property rewriting (preserving `@media`, `@supports`, `:hover`/`:focus`, pseudo-elements, gradients, shadows).
  - Phase 2: Read-batched computed-role DOM pass with effective alpha-composited background resolution, semantic badge/button preservation, table hairline normalization, media/photo protection, monochrome-dark SVG/icon lifting, and white-box raster icon attenuation.
  - Phase 3: `requestAnimationFrame`-budgeted `MutationObserver` + URL-change watcher + Shadow DOM injection + clean instant restore when backed off or switched off.
  - Phase 4: Interactive element fixer picker (`protect`, `invert`, `dim`, `hide-bg`) saving persistent per-domain selector rules.
- `src/background.js`: MV3 event script for defaults init, `Alt+Shift+D` command, live badge state, tab URL push notifications, cross-tab settings sync, and LRU domain-cache pruning.
- `src/popup/*` & `src/options/*`: Compact Antigravity-styled popup and full rules/settings management page with keyboard focus, native accessible range sliders, custom accessible switch controls, JSON import/export, and per-site rules/CSS overrides.

## Verification Strategy
- Unit tests (`tests/unit/color-engine.test.js`) via Node.js asserting color parsing, gamut mapping, contrast floors, badge pairing, gradient/shadow rewriting, and rule matching.
- Realistic fixtures (`tests/fixtures/`): `avito-like.html`, `eschool-like.html` (with same-origin iframe), `chatgpt-native-dark.html` (with live dark↔light toggle), `hybrid-false-positive.html` (false dark meta/class over white canvas).
- Real headless **Firefox 162** E2E verification script (`tests/e2e/verify_firefox.py`) over Marionette protocol: installs extension, tests all assertions, checks zero console errors, captures before/after PNG screenshots of every fixture plus popup and options pages for visual inspection.

## Non-Goals / Constraints
- Zero network requests, zero telemetry, zero external fonts/CDNs, zero build step or runtime npm dependencies.
- Never modifies user's real Firefox profile; all automated browser tests use an isolated temp profile.
