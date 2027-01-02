# C10 // Repeat, reload and readback controls

C10 is the existing ouroboros artwork for reset, retry, reload, refresh and rescan when the user is explicitly asking the same operation to run again. Do not infer permission or success from the glyph. Existing action, guard, selection, keyboard and pointer contracts remain authoritative. Keep the caption/property and accessible name; compact controls may show the artwork alone with their caption in the tooltip.

## Mechanisms in use

- Shared `ReloadButton`: C10 is the default for genuine reload. Its exact existing loading owner may choose the animated version. App Control process restart, Task Manager process restart and Time Machine's resynchronization-options opener explicitly opt out.
- Shared `ActionButton.repeatArtwork`: opt in only for actual operation repeats. `ModeButton.resetArtwork` and `TimeActionButton.resetArtwork` use the same artwork for their established hardware families. Do not create duplicate button or pointer components.
- Credenza RESCAN already uses the existing `LoadingOuroboros` with current-directory readback receipts. CPU++ hardware inventory already uses `LoadingActionButton` with its actual owner phase. Don't replace real owner progress with a decorative animation or infer it from a timer.

## Follow-up coverage

The initial shared rollout includes Tasks and Notes reload, Time Machine refresh of captured/stored readbacks, and widget header reloads. The direct controls follow-up covers genuine repeat readbacks for Camera gallery, Creation Station archives/loadouts/typography, Finance saved schedule/plans/backups/verified readback, Network hotspot and extra inventory, CPU++ status and settings, Time host status, Hub audio streams, Publisher saved references/queue/history, Weather/Cosmos sources, Git repository catalog and Git workflow library.

Remaining separately implemented Git queue/thread, changed-file inspection and run-inspector buttons, and any specialized owner-specific controls must be reviewed against their own component/permission contract before migrating. Keep actual labels where a meaning is security-critical. Undo/Redo, back/forward navigation, process/system restart, connecting, destructive actions and protected mutation/retry flows must not acquire new meaning or authority from this artwork change.
