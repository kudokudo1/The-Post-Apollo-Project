# Default widget // DW1 technical contract

Operator-approved reconciliation, 2026-12-09. WindowPanelFrame remains the canonical chassis. No second public frame type. Legacy contentData remains unchanged. New managed callers opt in using managed: true and provide managedBody: Component { ... }; WidgetChrome is an internal lazy composition, not a window or service owner.

Standard managed header: Soul, Prism, Tesseract, Cross Close; optional Reload only where the owner supports it. Prism uses the existing SoulPopup contextual visual-language view, never the global Projector. Owner supplies contextual explanations. Current size is acknowledged owner state; sizeRequested, closeRequested and reloadRequested are requests only. Existing window geometry, focus, masks and domain operations remain owned by the PanelWindow. No new services, timers or writers.

DW2: shared geometry adapter; DW3: locks; DW4: explicit enrollment, persistence and startup opt-in; DW5: Tomograph and Cherry; DW6: staged migration. No automatic activation. Native construction and interaction verification required before migration. Syntagma owns semantics; this is the technical contract.

## DW2 // bounded position intent

Managed callers may explicitly enroll position capability by providing positionSupported, geometryOutputName, geometryOutput, geometryArea and geometryFootprint (complete mapped surface, logical pixels). The canonical WidgetPositionPolicy calculates nine presets and rejects invalid or oversized geometry. The frame emits positionRequested(output,x,y) and positionResetRequested; the mounted owner alone validates output identity and commits through its existing spatial adapter. A request is not a native receipt. No new registration or routing authority; unsupported owners remain disabled. Existing sizeOptions/currentSize contract and direct gestures are retained. Actual owner binding, locks and persistence remain separate milestones.

## DW3 // independent locks

The frame exposes acknowledged positionLocked and dimensionLocked plus explicit lockSupported enrollment. Tesseract emits a pair of requested lock values; the owner must capture effective position on a new position lock, reject stale output or invalid bounds, and commit both preferences atomically. Manual position presets and dock reset are gated by position lock, size slider and direct gestures by dimension lock. Unlock requests remain possible when position becomes unavailable. Screen constraints can still force effective geometry. No persistence or startup behavior is activated. Nested menus keep independent authority. DW2 recovered here because PR #3490 merged into the DW1 branch after its main merge; verified main blobs lacked DW2.

## DW4 // persistence and lifecycle interface

Reuse TesseractMenu's existing KEEP OPEN, STARTUP RESPAWN, SAVE GEOMETRY and REPLACE SAVED OUTPUT controls. The frame accepts owner-acknowledged preferences and storage status only; emits explicit lifecycleRequested and geometrySaveRequested. Unsupported capabilities default false; nested management and unavailable geometry cannot issue requests. A deferred output requires explicit replacement intent; a normal save cannot overwrite it. No implicit save, close suppression, startup reopening, store instance, schema expansion or data-file access here. The mounted owner supplies the existing shell-owned WidgetGeometryStore, validates enrolled identity and canonical size level, handles acknowledged writes and one-time recovery, and enforces manual close/keep-open semantics. Current store allows only legacy prism ID and compact/expanded/large levels; DW5 must explicitly enroll Tomograph/Cherry and map fullscreen without changing prior Prism records. No production owner is migrated by DW4. Native construction and owner integration remain required.

## DW5a // Tomograph pilot

Tomograph adopts the canonical managed header, contextual Soul/Prism, size controls, bounded nine-position presets, dock reset and independent session locks. Preserve existing bottom/left reserve (15px sides, 92px top, 73px bottom), compact dimensions, service observations, history and body IDs. Existing owner-scoped body is reparented into the chrome body host; no second body or service. Persistence, keep-open and startup respawn are not enrolled yet. Cherry remains untouched: its dock shares the window, so movement requires separate safe window/dock geometry analysis. Native verification required before acceptance.

## Compatibility hotfix

Managed action signals on WindowPanelFrame use the `managed` prefix (e.g. `managedCloseRequested`, `managedSizeRequested`). WidgetChrome's internal signals and legacy subclass signals remain unchanged. TimeResyncPopup already declares closeRequested; the unprefixed DW1 signal caused a fatal inherited duplicate on native desktop loading. Tomograph uses the prefixed handlers. No changes to TimeSettings or resync authority.

## DW5b // Cherry header pilot

Cherry now uses the canonical managed header and existing contextual Soul/Prism/Tesseract/Close controls. The existing editor remains in the same lexical scope and is visually reparented into the managed body host. Escape dismisses contextual menus before closing. Existing mapped window, dock anchors, mask, compact dimensions, speech service instance, READ and STOP are unchanged. Position/lock capability remains unsupported because the dock and panel share the same mapped window; do not move the dock or advertise unavailable movement. Independent panel movement and persistence enrollment remain subsequent bounded work. Native startup and interactions must be checked before acceptance.

## DW5c // Independent Cherry geometry

Keep the fixed Cherry dock at its previous right/bottom coordinates in a 70x70 masked PanelWindow, and move the existing reader frame into one independently anchored PanelWindow on the same output. A Scope owns both and the original single speech service. Reader default frame dimensions and placement retain the old compact/expanded layout and Power clearance on ordinary screens; safe bounds take precedence. Use canonical WidgetPositionPolicy with complete reader footprint, output identity check, nine presets, dock reset and independent session locks. Closing only hides the reader frame, removes its input mask and keyboard focus; speech and text remain intact. No persistence enrollment yet. Native layer-shell mapping, dock and focus checks required. Two windows are intentional; no additional speech processes or timers.

## DW5d // Pilot persistence

Explicitly enroll tomograph and cherry in the existing shell-owned store. Preserve V2 document shape and legacy prism identity; map pilot fullscreen to existing stored large and back. V1 remains Prism-only. Each owner recovers once after store readiness, defers mismatched outputs, honors prior manual visibility and only respawns with saved opt-in. Keep-open blocks dock-toggle/implicit Escape, not explicit Cross Close. All writes are explicit SAVE GEOMETRY requests; replacement of another output requires explicit matching intent. No new store, timer, file or process. Source/behavior contracts cover both owner functions, coexistence and recovery; native verification required.

## DW6a // Managed header extension

Optional owner-supplied identity and extras Components are lazy-loaded only when present. Their implicit widths and spacing are reserved before allocating the remaining elided heading. No slot is created for legacy unmanaged callers; no new action authority. Identity and status/diagnostic fragments retain their owner bindings. Namespaced heading, divider, reload color and reload accessibility overrides allow specialist presentation without copying the common controls. Existing pilots remain opt-in with no custom slots. Company integration is the next separate migration; native checks pending.

## DW6b // Company shared header

Company opts into managed WindowPanelFrame while preserving city glyph cells, NO DATA badge, four mode rail, coverage Loader and native bridge. The owner routes shared size requests through its existing spatial router; positions, locks, lifecycle and persistence remain unsupported pending separate native geometry enrollment. Shared Reload retains every existing consent/edit guard and rechecks on dispatch. The existing body is reparented once without recreating map or service IDs. Escape dismisses contextual menus before closing. No extra window, writer, network or bridge activation. Source contracts updated; native viewport/focus verification required.

## DW6c // Finance shared header

Finance uses the canonical frame with its original five-level finance size policy. A separately optional owner-scoped extras item preserves the actual diagnostics button and feed badge IDs, without recreating their objects in a Component scope. Diagnostic popup keeps its real mapToItem anchor, modal work-area shield, and read-only rows. Shared size requests validate owner level and restore keyboard ownership; reload retains existing owner guards and read-only dispatch. Escape prioritizes diagnostics then contextual menus. Existing financial services, drafts, storage and write permissions remain unchanged. No geometry persistence, new processes or activation. Native compact header, diagnostics placement and focus checks pending.

## DW6d // Camera shared header

Camera adopts the unmodified default header and removes its mode-specific header spacing, as explicitly directed. The frame-local control column takes the canonical managed body rectangle; the existing measured control deck continues to determine Zoom actor and input geometry. Its original backing regions and browser viewport remain frame-local, with shared chrome above. Download is an optional Zoom-only fragment. No capture, browser, cleanup or file-operation authority changes. Existing three size levels and guarded refresh remain. Native Zoom placement, compact layout and input verification pending.

## DW6e // Tasks shared header

Tasks adopts unchanged managed chrome with existing compact/expanded/large portrait policy. The local feed badge and Notes saving EnergyProgressFace remain an optional header fragment. All six modes and existing owner-scoped editor instances stay mounted in the managed body. Frame-local Escape dismisses contextual menus before closing; editor focus handoff remains unchanged. No new reload, store, process, sync, write authority or persistence. Native editor layout and keyboard verification pending.

## DW6f // Trash++ shared header

Use the standard managed header and existing four size stages. Preserve the live GIO badge, warning colors, guarded refresh and toggle owner. Body height budgets follow the actual managed body rather than the former header. No change to recovery, archive, burn, receipt or confirmation authorization. Native compact layout and focus review pending.

## DW6g // Git shared header

Git retains the existing double-border frame, glow, selectors and diagnostics overlay. An unpainted WindowPanelFrame supplies standard managed chrome, with its original live badge and diagnostics control as an optional fragment. The existing subtitle moves into the body. Four owner size indices, refresh-only dispatch and close authority remain intact. No Git mutation, repository or automation changes. Native focus, overlay stacking and compact layout verification pending.

## DW6h // Hospital shared header

Hospital retains its full-height mapped window, floor rail, action bay, room navigation and original frame. Standard chrome hosts the existing intercom, phone and live status controls via external extras, with dropdown coordinates mapped from the actual button items. Width-only selection retains four display-clamped stages, deduplicates equal widths and requests keyboard ownership on change. No Room, session, dispatch or authorization changes. Native layout, dropdown stacking and focus pending.

## DW6i // Notifications Hub shared header

The native right-anchored full-height window and translucent frame remain unchanged. Standard managed chrome supplies width selection, Soul, Prism and whole-hub close. Existing stored-count glyphs are header extras; search and filter strip follow the actual shared body inset. Individual card dismissal, Clear All review, history and policy ownership remain independent. No reload action invented. Native compact layout and focus pending.

## DW6j // Apollo Hub shared header

Apollo Hub retains its mapped layer window, cyan inner frame, four existing width/height stages, mode strips, live bridge, tile editors and picker overlays. Managed chrome owns the common controls; EDIT/VIEW remains an owner-specific header extra. The existing Column is reparented into the managed body and its scroll budget excludes the already reserved header. Escape dismisses contextual menus before closing while the separate picker Escape route remains unchanged. No reload or geometry persistence enrollment, service or writer changes. Native focus, picker stacking, compact and maximum geometry verification pending.

## DW6k // Time shared header

Time retains its three portrait targets, white frame, mode-aware magenta heading, measured accuracy indicator and owner-specific resync options control. The existing status and sync objects are mounted in an external header extras row; the popup is anchored from the actual sync trigger. Shared body hosts the same mode/page objects. Escape prioritizes the resync popup, then contextual chrome, then whole-window close. No clock, alarm, Machine, authorization, service or persistence changes. Native compact heading fit, focus and popup interaction pending.

## DW6l // Weather Station shared header

Managed chrome is a transparent overlay above the original 62px workspace boundary. Existing INDEX, TERMINAL, provider diagnostics and source badge remain owner-scoped header extras. Four size levels use the existing ChassisSize policy. Terminal cutout, viewport, rail, footer, external Kitty geometry and provider owners are preserved. Native pointer pass-through, contextual popup stacking, terminal visibility and compact header fit remain verification gates.

## DW6m // CPU++ shared header

Transparent managed chrome overlays the existing mode rail; preserve mode row, monitoring and actuator geometry. Existing scan diagnostics and observation badge retain owner scope; Reload delegates to refreshCpuMenu with the same busy gate. Four resize stages and Notifications fullscreen alignment remain unchanged. Native overlay pointer routing, contextual stacking, compact fit and refresh focus pending.

## DW6n // Forest shared header

Transparent managed chrome preserves the 56px workspace boundary and existing four Git-bounded resize stages. WORK, diagnostics, read-only Rescan and observed model residency stay owner-scoped. Internal Close controls and fixture gates are unchanged. Native contextual stacking, pointer routing and heading fit remain verification gates. Native host twice stalled after dormant phase 0. An experimental close-time chrome unload caused an earlier JOINED_DB_GATE_INCOMPLETE failure and is reverted. Fix the observed invalid Tesseract descendant-layer anchor with explicit local geometry; retain diagnostic markers. Root cause and native acceptance remain unverified.

### DW6n native correction V3

Native run 48642214783 confirms the invalid Tesseract anchor is gone and joined database phases pass again, but the host stalls after dormant phase 0 and before the phase 1 entry marker. Consolidate the header into the existing Forest frame, keeping its managed loader above the unchanged body and eliminating the redundant transparent SurfaceFrame. On native failure, run the same unprivileged native harness against the pinned pre-migration tree e7aac4adb8373b44af60ea6c16104c799566234c in the same runner. Baseline comparison is diagnostic only; candidate failure remains fatal. No native assertions or timeout changes.

## DW6o // App Control shared header

App Control previously had no global title band and one fixed 834x674 window. Add a 56px shared header above the unchanged three-pane workspace (834x730 total) with one existing geometry option, no invented resize stages or refresh action. Preserve selector/search/detail layouts and destructive confirmation priority. Native header fit, focus and smaller output geometry pending. Forest DW6n merged with native failure: pinned original passed the dormant phases while candidate stalled; keep regression open for separate repair.

## DW6p // Messaging native header (bounded)

The Social FloatingWindow is a compositor-owned shared viewport. Native Sessions/Telegram receive the managed header and a 56px local body inset within the existing rectangle, only when no companion sheet or external provider owns geometry. Discord/browser/desktop provider masks, PHONE stage coordinates, settings/publisher layouts, shared geometry leader/follower protocol and send authority remain unchanged. No resize stage or reload is invented; Sway owns size. External and companion migration remains explicitly deferred pending owner coordination and native actor geometry acceptance.

## DW6r // Media Deck

Mounted through Mediaplayer.qml; add managed Soul, Prism, Tesseract and Close to the existing cyan frame. Keep the dock as sole visibility writer via closeRequested; both Escape routes dismiss contextual menus first. Preserve 520x850 original workspace geometry by adding a 56px header to total height (906px). No new size stages or reload action; no change to MPD/MPRIS adapters, select/load/play, audio experiments, polling, display/cassette/control dimensions or screen placement. Native fit on smaller outputs and focus remain acceptance gates. Initial inventory exhausted: unmounted PrismW excluded; Messaging and Projector bounded; Forest native regression outstanding.

## DW7a // Forest native regression recovery

DW6n (#3587) merged despite a failing native host. The same-run pinned pre-migration comparison passed the dormant-task phases at 1366x900 and 770x450; candidate stalled between phases 0 and 1. Restore the exact pre-migration ForestW source, its matching source contracts and native harness/workflow from e7aac4adb8373b44af60ea6c16104c799566234c. Verified all five current blobs still match the DW6n head before restoring. Keep the independently confirmed shared Tesseract descendant-layer geometry correction. No native test skip, timeout increase, fixture substitution, service or authority change. This is recovery to the passing comparison baseline, not a root-cause claim or a completed shared-header migration. Native candidate verification on current main is mandatory; Forest is explicitly deferred for a smaller, independently verified header integration after recovery. Other migrated owners are unaffected.

## DW7b // Messaging local surface reconciliation

Extend DW6p only to locally owned Publisher and pre-dock provider-access surfaces, preserving the 56px local header and original outer rectangle. Gate out every externally selected actor, Settings and PHONE. Their masks, forward/inverse geometry transformations, stage coordinates and helper dispatch remain byte-identical. Escape dismisses visible contextual menus before the existing companion return action; hiding the local header dismisses menus without destroying the loader. No actor geometry, permissions, publication, authentication, transmission or storage changes. External provider docking and Settings/PHONE remain deferred for a separate native geometry contract. Native local fit, transitions and external actor visibility still require acceptance.
