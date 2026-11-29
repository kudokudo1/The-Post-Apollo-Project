# HOLOGRAM // Light + Space + Soul
## Universal Post-Apollo experience architecture and delivery roadmap v0

**Date:** 2026-11-29. **Status:** Operator-directed product vision; proposed technical architecture, awaiting document review. **Owner:** Post-Apollo project MODEL; cross-repository implementation remains with respective owners. **Scope:** documentation only; no runtime activation, installation, merge, protected permissions or staffing transfer. Preserve Tesseract's active assignment and Stage Director startup recovery.

## 1. Operator vision

Post Apollo is the integrated desktop environment, not merely its Quickshell bar. Hologram is the user-facing machine for shaping how the entire environment looks, moves, sounds and is arranged. Light + space = Hologram; Prism + Tesseract = Hologram, with Soul providing meaning, explanations and the Post Apollo flair.

The operator's original appearance already spans Quickshell, SwayPX, desktop backgrounds, Kitty and its CRT/shaders, Vesktop, browser and other applications. Capture these actual configurations as Original Post Apollo, not a guessed recreation. A user should be able to edit Post Apollo red once and propagate it to supported consumers without editing each application's files or recoding widgets. Users can select sharp or rounded corners, transparency, glow, materials, motion and sound; Honey may drip, a luminous theme may shine or glitter. Those are presentation variations of the same functioning system, not duplicated widget implementations.

Ordinary customization must be possible in the UI, with code editing reserved for advanced development. Preserve the working Guide initially; its navigation currently feels abrupt to the operator. Later provide stable navigation, graphical examples, richer colors, contextual Soul, and safe demonstrations rather than frequent page jumps. The exact Hologram layout, names of tabs, theme artwork and defaults other than existing behavior are not finalized.

## 2. Boundaries and shared ownership

| Domain | Responsibility |
| --- | --- |
| Hologram | Unified user-facing experience editor, profile composition, preview/apply/status/recovery |
| Prism | Authoritative appearance data, semantic color roles and visual inspection |
| Tesseract | Spatial intent, supported sizes/placement, widget preferences and locks |
| Atlas | Discoverability, live spatial/inventory projection, guide and capability inspection; not another authority |
| Soul | Contextual meaning, help and safe visual demonstrations |
| Syntagma | Canonical shared semantic grammar, interaction and operator/agent rules; link rather than duplicate |
| SwayPX / Stage Director | Native scene, output, surface lifecycle, seat focus and future placement coordination; compositor truth remains native |
| Quickshell | Shell presentation, internal transitions, component state and existing owner-controlled requests |
| Time Machine | Actual workspace/session/window restoration and contents where supported; not theme or shell profile ownership |
| Universal Connections / Settings++ / App Control | Existing provider, settings, installation and authorization owners; coordinate through their contracts |
| Forest / Hospital | Optional user-authorized assistance and development/diagnosis; not additional theme execution authority |

See [spatial request ownership](../../docs/spatial-request-ownership.md), [Koinoikos](../../docs/koinoikos-focus-mode.md), [Syntagma AGENTS](https://github.com/kudokudo1/Meta-Apollo-Logos-Syntagma/blob/main/AGENTS.md) and [visual grammar](https://github.com/kudokudo1/Meta-Apollo-Logos-Syntagma/blob/main/OPERATE/POST-APOLLO-ICON-GRAMMAR.md). The merged spatial router #3273 and registry/Atlas #3274 are the foundations, not evidence that all native geometry/focus capabilities work. Stage Director gray-screen recovery remains independent; keep the temporary fixed Quickshell backend until a verified explicit single-authority handoff. No compositor replacement or live installation implied.

## 3. One appearance source, many consumers

```text
Manual edits / presets / wallpaper-derived palette
                      |
              Hologram draft editor
                      |
            validated Prism revision
                 /             \
    native shared bindings    translation adapters
        Quickshell             Kitty / SwayPX / GTK / Qt
        Post Apollo UI         Vesktop / browser / shaders
                 \             /
               per-target receipts
                      |
               Atlas / Hologram status
```

Proposed versioned appearance format (illustrative keys, not a frozen schema): identity/version/revision, palette (named color values), semantic roles (CPU, memory, disk, warnings, etc.), surfaces (radius, opacity, border, shadow, glow, typography, spacing), motion (duration, easing, distance, opening/closing, reduced motion), materials/effects (approved assets and bounded parameters), sound events (asset reference, gain, enablement), scoped overrides and compatibility metadata. Store physical color values separately from their semantic usage. Preserve readable contrast and distinguish execution/warning states; don't silently change meaning when a palette changes. Existing Colors.qml resource mapping and any owner-specific exceptions must be reconciled with Syntagma before migration, not rewritten from memory.

Native consumers bind directly to validated in-memory data; foreign applications receive generated native configuration or supported API requests. Prefer existing extension points and templates, not forks. One adapter per application/toolkit family; keep compatibility/version rules in the adapter, not each theme. Preserve user settings by isolating owned generated fragments and using documented includes/APIs; never wholesale overwrite unrelated files. Existing palette and component defaults remain fallback until the new path is verified. Wallpaper extraction generates a draft, not an independent competing palette writer.

A revision may converge across apps at different times. Do not promise an atomic visible change across unrelated processes. Validate and stage all outputs, show affected targets, explicitly apply, record prior known-good files and exact revision, atomically replace owned fragments where possible, invoke bounded native reloads and reconcile actual results. Distinguish prepared/written/reload requested/applied verified/restart required/unsupported/failed/conflict. Never silently restart apps, close sessions or retry ambiguous external effects. Roll back only owned unchanged revisions; protect concurrent manual edits. Preview must be reversible and separate from save/apply. Track generated artifacts, not unrelated user secrets.

## 4. Profiles are composable, not monolithic

| Profile | Contents |
| --- | --- |
| Color profile | Palette and semantic role bindings |
| Appearance/theme | Palette reference plus materials, typography, radius, transparency, glow, motion, effects and sound |
| Widget profile | Default opening sizes, positions, locks, keep-open/startup preferences, scoped appearance overrides |
| Module/bar arrangement | Module identity, ordering, placement, supported visibility and bar configuration |
| Shell setup | References to selected theme, widget and module profiles, and explicitly scoped shell configuration/shortcut preferences |
| Time Machine snapshot | Actual running desktop session, workspace/window state and supported app contents, separately owned |

Use stable IDs, schema versions, revision references and explicit defaults. Changing a theme does not move widgets; changing widget profile does not change colors. Complete setup application is explicit, not a side effect of theme preview. Commands/shortcuts are distinct from appearance data: only supported declarative settings or references to separately reviewed actions; never execute arbitrary commands on importing a theme or setup. Workspace state belongs to Time Machine. Do not conflate shell startup preferences with actual current visibility or session restore.

Inheritance proposal: global theme -> app -> widget -> instrument -> component. Each supported override has reset-to-inherited, and UI shows effective value and its source. More specific supported override wins; semantic safety and accessibility limits remain enforced. Profile formats, durable paths, migration strategy and writer ownership require a later contract.

## 5. Spatial and motion integration

Use the shared registry and spatial request interface, not per-feature hard-coded widget lists. New widgets register once on mount, then Atlas observes their current owner state and can eventually advertise supported controls; registration is not authority. Preserve distinct module, widget, instrument and overlapping domain concepts. Current Atlas tracks owner-reflected geometry, not all native compositor moves; upgrade with verified native observations and identity/lifetime correlation. Retain static Guide/Locations navigation until deliberately redesigned. Koinoikos uses the same discovery foundation when its migration is qualified.

Coordinate SwayPX outer-surface motion with Quickshell internal animation. SwayPX is authoritative for actual scene geometry and seat focus, Quickshell owns its content transforms and interaction lifecycle. One executor per spatial capability; do not animate the same coordinates from competing engines. Map/unmap, mask/input region, keyboard acquisition, lock, focus, clipping, dock reserve and native guest grouping remain correct throughout transitions. Existing widgets may remain mapped while closed, so native map animations alone may not trigger opening transitions. Reuse a shared lifecycle state machine (closed/opening/open/closing), retarget/reverse/cancel rapid toggles, and define explicit input/focus readiness at transition boundaries. Preserve current behavior as an instant fallback and honor reduced motion. Test real SwayPX layer-shell support before choosing compositor effects; do not assume XDG animations apply to masked panels. Stage Director's Social/Company/Weather native guests require their owner-specific qualification.

Motion examples: slide from the actual dock toward the chosen widget position, fade/reveal instruments, coordinated resize, bounded material-specific shine/drip/glitter. No per-frame subprocesses or polling. Stop invisible particle/timer/animation work and ensure frame-rate/resource budgets, especially CPU++ graphs. Offer minimal/light/standard/rich/custom effect presets and independent reduced motion. Avoid animations stealing focus, moving other widgets or changing functional state.

## 6. Sound and materials

Shared components emit semantic presentation events (hover, press/click, toggle, open/close, success/warning/failure); one sound service resolves the active profile, respects global/category mute and volume, rate-limits hover and overlapping playback, and does not signal success before operation confirmation. No per-button process launches; optional low-latency reusable audio backend coordinated with existing audio owner. Sound failure must not block an operation. Material/effect assets use bounded parameters and approved shaders; do not execute downloaded code. Asset licensing, shader compatibility and GPU budgets are verified per target.

## 7. Existing source and upstream acquisition

Inspected Post-Apollo source at planning time: components/Colors.qml (fixed shared color singleton and resource roles), SurfaceFrame.qml (fill, border, opacity, radius), WindowPanelFrame.qml (composed surface and glow spreads/opacities). Build on those components, not a duplicate styling framework. Audit hard-coded overrides and specialist artwork before claiming global coverage. Current actual external theme files on operator Fedora are not yet inventoried.

Reference set (operator-provided videos and transcripts, inspiration not verified adoption):
- Qt/GTK theming: https://www.youtube.com/watch?v=VC4ecxd6dn8
- Rofi wallpaper-driven switcher: https://www.youtube.com/watch?v=PLb2lA9jBCI
- Preset multi-app switcher: https://www.youtube.com/watch?v=wHwagGgfHa4
- Quickshell modular/bar tutorials: https://www.youtube.com/watch?v=MRQxAxJ_APw ; https://www.youtube.com/watch?v=g_I4hwCuDyQ ; https://www.youtube.com/watch?v=Rj4Axx_WGfk
- Caelestia review: https://www.youtube.com/watch?v=ArZM8wXXmp0
- Omarchy reviews: https://www.youtube.com/watch?v=Urq__zOwQqg ; https://www.youtube.com/watch?v=r1TGWAIoWy0
- Reverse-engineering discussion: https://www.youtube.com/watch?v=7h7FYGF7tuQ

Acquisition candidates: [Omarchy](https://github.com/omacom/omarchy) (template/application orchestration), [Matugen](https://github.com/InioX/matugen) and [templates](https://github.com/InioX/matugen-themes) (palette generation/translation), [Tinted Theming](https://github.com/tinted-theming/home) (palette interoperability), [Kvantum](https://github.com/tsujan/Kvantum) (Qt styling), [Caelestia](https://github.com/caelestia-dots/shell) (fluid presentation). Research each pinned upstream revision, actual license and individual asset attribution, dependencies, supported OS/versions, security, native reload behavior and maintenance costs before copying or importing. Prefer existing compatible components over bespoke patches; do not install whole distributions or copy paid/private code. No third-party code acquired in this documentation change. Reverse engineering belongs to separate authorized compatibility/hardware research, not a theme permission.

Adapter candidates: Quickshell native bindings; SwayPX existing theme/color interface and separately qualified motion support; Kitty owned include plus supported live reload; CRT shader parameters; desktop wallpaper/cursor/fonts/icons; Vesktop CSS; browser-specific themes (Brave limitations must be tested); GTK3/GTK4/libadwaita, Qt5/Qt6/Kvantum, sandboxed apps and editor/other terminal templates. Each has distinct capability/restart behavior; don't force toolkit themes on apps that override them. Prefer family adapters to individual applications. No claim all apps support full appearance control.

## 8. Delivery roadmap (proposed work packages, parallel where independent)

| Phase | Deliverable | Evidence gate |
| --- | --- | --- |
| H1 | Inventory actual Original Post Apollo configuration and source ownership; upstream evaluation | Exact paths/versions, redacted inventory, license and compatibility matrix; no live writes |
| H2 | Canonical appearance schema, resolver, validated revisions, default palette | Round-trip, invalid/future schema rejection, inheritance and semantic role tests; preserve original values |
| H3 | Quickshell Colors/component reactive pilot | One UI color edit updates multiple existing components without reload or state loss; original appearance comparison |
| H4 | Translation adapters, Kitty first, then SwayPX colors, GTK/Qt, Vesktop, CRT, browser/other | Generated diff, isolated fixtures, per-target receipts, rollback, actual supported native update |
| H5 | Shared widget motion lifecycle, SwayPX coordination | Native rapid-toggle, mask/focus, resize, multiple widgets and guest checks; known-good fallback |
| H6 | Material/effects parameters and theme examples | Bounded GPU/CPU cost; closed-widget quiescence; readable visual states |
| H7 | Shared semantic sound service and profile | Mute, gain, rate limit, no false success, no audio routing changes |
| H8 | Composable appearance/widget/module/setup profiles | Independent apply, safe persistence, rollback, monitor mismatch and concurrency checks; TimeW boundary |
| H9 | Hologram UI and Guide redesign | Stable UI navigation, interactive samples, live Atlas, preview/apply/status; no routine config editing |
| H10 | Import/export/distribution and compatibility catalog | Data-only import validation, licensing/provenance, target capabilities and migration/rollback |

H1/H2 research and Tesseract/Koinoikos work may proceed independently; H3 and isolated adapter fixtures can parallelize after common schema review. H5 native Stage Director takeover depends on recovery, but Quickshell internal motion pilots need not wait. H8 spatial profile writes depend on existing geometry persistence/registry and owner coordination. H9 may expose each verified feature incrementally instead of waiting for all targets. Avoid global migrations while CPU++ optimization, Forest, TimeW or other owners are changing shared seams; review and coordinate before touching shared components.

## 9. Acceptance and continuing records

A successful prototype: edit one named red in Hologram, preview it, apply it to two distinct real consumers, verify each result and revert it without altering unrelated settings or restarting the desktop. Extend to supported apps with visible partial-application status. Original theme remains reproducible. A new widget inherits shared presentation and is discoverable by one registration without editing Atlas; it can open/close fluently without input or geometry regressions. User can independently save appearance, widget arrangement and shell setup; Time Machine still owns running-session restoration.

Maintain this roadmap with linked milestone PRs/issues, exact commits, test outcomes, compatibility exceptions, operator decisions and recovery pointers. Mark proposed/implemented/CI verified/native verified/operator accepted separately. Keep original operator scope; report collisions and blockers. Proposed Syntagma rule for later review: new components expose reusable supported appearance/motion controls rather than permanently hard-coding presentation where shared infrastructure fits. This project-local contract does not itself amend canonical Syntagma rules or grant runtime/merge authority.
