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
