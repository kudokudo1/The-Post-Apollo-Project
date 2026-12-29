# Tesseract / Koinoikos / Stage Director — spatial request ownership

**Direction:** Operator-approved bypass of the SwayPX Social resize startup regression while building the shared spatial system. Preserve known working Social Smoothness staged baseline `5414e450`; recovery of the gray-screen test `1cbca167` remains with its owning worker. This is not approval to install, activate or merge a compositor.

## Current executable path

Tesseract's Prism and Company user geometry requests go through one shell-owned `SpatialRequestRouter`. The fixed Quickshell adapter invokes the exact mounted widget owner's existing validated size or position methods. A standalone widget preview without an injected router uses the same local adapter. A mounted router's refusal or exception never falls through to another backend. No IPC command, polling, duplicate geometry store or native control path is introduced.

- Size is a widget-specific semantic level, not a compositor rectangle.
- Move/preset coordinates are output-local logical values, bound to the named current output. The owner still clamps and checks locks/readiness.
- Reset returns to the owner's existing dock default.
- Local success means **requested**, not native configuration, commit, presentation or seat-focus confirmation.
- Visibility/preferences, recovery and lock capture remain owner-local in this slice. No focus or TimeW dispatch changes.

## Future transfer

1. Consolidate widget enrollment and geometry/lifecycle policy. Consume the read-only Sway output observer separately from the executor; observations are not admission.
2. Integrate Koinoikos widget-only focus requests using the same interface. Preserve the current held Super+grave gesture, local text/edit focus, unrelated ordinary application focus and existing shortcuts until replacement is verified. Do not represent logical selection or a Qt focus pulse as native delivery.
3. Stage Director owner provides a real native identity/lifetime and geometry/focus request contract after runtime recovery. Reuse the compositor's existing scene, output and seat facts; namespace is not authority. Include request correlation, target lifetime, output/geometry revision, accepted/refused/stale outcomes and actual native observation. Distinguish configuration, committed geometry and presentation; do not claim a native result on local acceptance.
4. Transfer per enrolled capability only after native acceptance and explicit operator approval: quiesce old requests, revoke old execution route, establish fresh native target identity and revision, select one new backend, verify ordinary desktop behavior and rollback. No retry/fallback to the old executor after a native rejection or ambiguous result.
5. TimeW protected restore, Stage Director's existing Social/Company/Weather containment, and Autoscroll remain separate owner/gate scopes. Shared observations are not additional execution authority.

This interface is a development foundation, not a second compositor. The present backend is fixed, not a user-switchable setting. Native focus, monitor movement, multi-window transactions and ownership transfer are not implemented here.

## Live widget registry and Prism Atlas

The shell owns one `SpatialWidgetRegistry`. At each new widget mount in shell.qml, add one `SpatialWidgetRegistration` inside the actual owner, referencing the shared registry:

```qml
TesseractBackend.SpatialWidgetRegistration {
    registry: sharedWidgetRegistry
    owner: myWidgetWindow
    widgetId: "my-widget"
    displayName: "MY WIDGET"
}
```

Mount/unmount automatically enrolls/removes the exact registration. The CI inventory checks that future W-suffixed shell widget mounts each declare one unique registration. Do not add a second Atlas list. Prism → ATLAS → WIDGETS shows current owner state and a miniature output map, with positions and dimensions bound to the original owner. The existing static LOCATIONS map remains the module navigation guide, not a live spatial map. Layer-shell coordinates are requested estimates in desktop-global logical coordinates; Social uses its existing reported shared rectangle and does not invent an output assignment. Unsupported, hidden, ambiguous or missing geometry is disclosed. Closed widgets remain in the directory, not on the live map. No polling or independent geometry persistence. Native changes outside the exposed owner properties are not yet observed; Stage Director will replace estimates with authoritative geometry after recovery. Registration is discoverability, not permission to manipulate a surface; only the existing Prism/Company resize and Prism movement capabilities are routed. Koinoikos migration remains next.

## Creation Station independent geometry

Creation Station is a separate registered owner `creation-station`, not a
Projector attachment. Its initial dock placement reserves the ordinary compact
Projector footprint as an output-bounded default; neither live Projector
placement nor size participates in its dimensions or position. Its title drag,
three horizontal chassis levels, session-only intermediate resize ticks,
position presets/reset, locks, lifecycle consent and explicit V2 save use
the shared local dispatcher and independent `creation-station` geometry
record. Projector keeps its previous `prism` record. Music Creation Station is
unchanged. No shared native writer or compositor placement receipt is added.
