# Hologram H1a / H2a — source inventory and portable palette

**Status:** Source inventory partial; offline executable palette policy. No live apply, local writes or new authority. Parent roadmap PR #3277 and coordination issue #3279. Existing Tesseract work remains separate.

## H1a inspected repository sources

Baseline main: 0201f17d6b87b5ed94331ee6129b289f57ceadf3.

| Source | Existing ownership / next use |
| --- | --- |
| components/Colors.qml | Twelve exact fixed named colors; resourceColor maps subjects to those colors. Execution/warning state colors are caller-owned. Preserve semantics and audit exceptions before converting roles. |
| components/VisualLanguage.qml | Shared glow, spread, opacity, sampling and state recipes; candidate parameter source, not replace with duplicate effects engine. |
| components/SurfaceFrame.qml | Fill, border, opacity, radius, clipping; shared chassis styling seam. |
| components/WindowPanelFrame.qml | Composes surface and independently controlled glow planes; geometry and keyboard policy remain caller-owned. |
| components/qmldir | Colors and VisualLanguage singletons and existing component families; use existing module system. |
| docs/spatial-request-ownership.md | Existing single temporary spatial dispatcher, registry, live Atlas boundaries. |
| widgets/PrismHelpContent.qml | Existing Guide/Locations/Widgets tabs; leave navigation intact for now. |
| MODEL/components/visual-language-recipes.md | Existing operator-approved appearance decisions and exceptions; consult before migration. |

H1 remains incomplete: exact installed user configuration for SwayPX, Kitty, CRT, Vesktop, browser, wallpaper, GTK/Qt and other consumers has not been inspected on the operator's Fedora host. Do not call the seed a complete capture of Original Post Apollo. Upstream pinned source/license/compatibility audit also remains pending. No package installation or host commands were executed.

## H2a actual contract

`services/hologram/OriginalPalette.json` is an exact portable **Quickshell palette seed**, extracted from the existing Colors singleton. All twelve values unchanged. `PalettePolicy.js` validates a parsed JSON-shaped record with version 1, safe stable ID, nonnegative safe integer revision and exactly twelve six-digit RGB colors. Unknown fields, invalid IDs, control characters, unknown colors and unsupported versions are refused. Lowercase colors normalize to uppercase. No arbitrary CSS, commands, paths, or scripts are accepted. Edit returns a fresh normalized draft with an incremented revision for actual change, no increment for identical normalized value, refusal on stale expected revision or overflow. Original input remains unchanged.

This is a pure in-memory policy, not an import parser, storage writer, persistent compare-and-swap, authorization, or application adapter. Future untrusted import must validate raw size, duplicate JSON keys and asset boundaries before calling the policy. Revision numbers here describe drafts; only a later single owner can publish an active revision. No native QML binding or live theme switching yet. Existing Colors.qml remains unchanged, preserving original runtime. Semantic role mappings, layered overrides, materials, sound, motion and active revision lifecycle are later work, not accepted extra keys in this narrow contract.

## Verification and next

Four selected committed-source JavaScript test bodies / 46 assertions passed in isolated JS execution. Hosted Node workflow pending; no live or native QML test performed. Seed parity test intentionally catches future changes to existing default color source, so owner-approved default changes must update the seed together until the runtime uses a single source.

Next: coordinate H1 read-only host inventory, inspect upstream templates and native reload support, establish H2b active revision ownership/validation and shared Colors binding pilot without changing semantic assignments. User acceptance must demonstrate a real color change reaching existing components and then a second application, preserving unrelated settings and rollback.


### Rose palette extension (operator decision, 2026-12-24)

`Colors.rose` is `#C94375`, a warm magenta-family companion. Existing semantic assignments and twelve original colors remain unchanged. The Quickshell portable seed now uses version 2 (thirteen exact named colors); the exact version 1 seed remains in `OriginalPaletteV1.json`. Validation and editing preserve either version and its exact keys without silently upgrading or assigning Rose an existing semantic responsibility. Other applications retain their own versioned adapters.
