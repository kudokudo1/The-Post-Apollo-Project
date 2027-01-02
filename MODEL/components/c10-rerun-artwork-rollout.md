# C10 // Repeat, reload and readback controls

C10 is the existing ouroboros artwork for reset, retry, reload, refresh and rescan when the user is explicitly asking the same operation to run again. Do not infer permission or success from the glyph. Existing action, guard, selection, keyboard and pointer contracts remain authoritative. Keep the caption/property and accessible name; compact controls may show the artwork alone with their caption in the tooltip.

## Mechanisms in use

- Shared `ReloadButton`: C10 is the default for genuine reload. Its exact existing loading owner may choose the animated version. App Control process restart, Task Manager process restart and Time Machine's resynchronization-options opener explicitly opt out.
- Shared `ActionButton.repeatArtwork`: opt in only for actual operation repeats. `ModeButton.resetArtwork` and `TimeActionButton.resetArtwork` use the same artwork for their established hardware families. Do not create duplicate button or pointer components.
- Credenza RESCAN already uses the existing `LoadingOuroboros` with current-directory readback receipts. CPU++ hardware inventory already uses `LoadingActionButton` with its actual owner phase. Don't replace real owner progress with a decorative animation or infer it from a timer.

## Follow-up coverage

The initial shared rollout includes Tasks and Notes reload, Time Machine refresh of captured/stored readbacks, and widget header reloads. The direct controls follow-up covers genuine repeat readbacks for Camera gallery, Creation Station archives/loadouts/typography, Finance saved schedule/plans/backups/verified readback, Network hotspot and extra inventory, CPU++ status and settings, Time host status, Hub audio streams, Publisher saved references/queue/history, Weather/Cosmos sources, Git repository catalog and Git workflow library.

Remaining separately implemented Git queue/thread, changed-file inspection and run-inspector buttons, and any specialized owner-specific controls must be reviewed against their own component/permission contract before migrating. Keep actual labels where a meaning is security-critical. Undo/Redo, back/forward navigation, process/system restart, connecting, destructive actions and protected mutation/retry flows must not acquire new meaning or authority from this artwork change.

## Specialty pass

The Git project map, PR queue/thread refresh, workflow refresh in GitW, changed-file reload and Run Inspector now reuse the same artwork within their existing button faces. The queue's actual busy and completion overlays and labels remain unchanged; the static C10 is shown only when idle. Hospital's prior compact reverse-arrow repeat actions adopt C10 only while the label denotes Refresh; the textual busy labels are retained. Social organization refresh-role buttons distinguish actual REFRESH/RELOAD from RESTORE and VALIDATE (which keep their labels), and the adjacent direct local file/link readers use the same static artwork.

Explicitly retained: Finance's initial local storage load (not an ordinary readback), Universal Sign-In/verified host context and Telegram session rechecks (trust/authority-specific meaning), Phone readiness, Hospital PX attach capability check, status-bearing CPU++ workflow-catalog reload, and the distinct process-restart/Time sync-options affordances. Existing Camera retry Zoom and Weather retry-news already use ResetButton; CPU++ mouse endpoints and hardware inventory use actual LoadingActionButton. Hi-Fi's internal media controls do not expose a labeled generic Refresh/Rescan: disc exchange, player navigation and eject are physical operations, not repeats. No new access, background request or playback action is created by this pass.


## Exact owner lifecycle projection

`repeatLifecycle` is an optional visual-only property on existing ActionButton
repeatArtwork, ModeButton/TimeActionButton resetArtwork, and ReloadButton. Null
preserves static C10. An actual owner may bind an existing `{phase, progress}`
projection or instantiate `RepeatOperationLifecycle`: begin only after an
operation is admitted, advance only with measured progress, and complete only
with an exact matching token and verified success, failure or cancellation.
Unknown progress is -1. Duplicate begin and stale terminal tokens are refused.
The helper schedules no work, changes no action/availability, and grants no
authority. Existing LoadingActionButton/ReloadButton phase bindings continue
to work. Owner-specific queued/admission/terminal evidence remains mandatory.

## Network and CPU++ owner lifecycles

The shared Repeat lifecycle is bound to the actual receipt, with unknown progress (-1) rather than a timed estimate. Network hotspot reads settle only on the typed list result; inventory mode/read epochs reject stale and wrong-type results (including switching away and back). CPU++ VM and ZRAM observations use existing stdout/exit parse gates; selected ZRAM identity/size and revocation cancel stale reads. Memory refresh observes its actual scanner result. Screen inventory handles verified private output readback and timeout retirement, diagnostic archive tracks list separately from saves, and keyboard config inspection waits for both stdout and exit and accepts only an actual installed/not-installed observation. None of these controls start another service or grant additional permission.

Existing hardware and mouse inventory loading owners remain intact. The CPU++ chassis-wide refresh is the existing Fluoroscope right cuff, not a separate header key. Its explicit request holds one exact ticket for SystemTelemetry and the already mounted Memory pane if present. Both must settle before success; busy owners refuse, selection changes revoke presentation, and a failed or expired child cannot become success. No added acquisition, no idle face change. Time host status and local Social/ID use their separately owned shared readback lifecycle implementations.
