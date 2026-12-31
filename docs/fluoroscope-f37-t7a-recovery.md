# Fluoroscope // F37 + T7A recovery

The archive is the exact SVG from Kudo's Dec 4 saved chat message, with only the trailing question removed. ViewBox -13 -10 186 100. The hardcoded red security illustration, green signal and THREATS // 799 are artwork, not system facts, and must not be used as live telemetry.

- [Original F37 + T7A SVG](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=fbc84413-b3a6-4c05-adef-51b5f485aa4d)
- [Animation checkpoint](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=27a7d88c-e787-4729-bd46-9cc08bf4848c)
- [T7A foreground layering decision](https://chatgpt.com/c/6b0b6726-9fb0-83ea-8d64-9b7b50feca38?messageId=669a92fd-0e32-48f0-9957-de6f034c1f3f)

The runtime chassis retains the original white-magenta geometry. Kudo's current direction and the archived animation checkpoint specify left cyan Diagnostics and right orange Refresh: these cuff colors are corrected in the runtime asset only. The semantic frame, permanent grid, 15px telemetry rail, text and foreground waveform are separate QML rendering layers. The supplied static artwork remains immutable.

The QML component is an artwork base, not a measurement collector or replacement for existing controls. Its default is UNVERIFIED, no fabricated data and no running animation. Set evidenceAvailable, diagnosticState (live/scanning/reviving/stalled/offline/unverified), signalPoints (F37 coordinate pairs), and optional telemetryLabel/telemetryValue from an actual owner. Signal points may cross the primary area's lower border into the rail. Colors are semantic inputs; an owner can choose green for genuine activity. The design preview is explicit and marked PREVIEW // EXAMPLE; it is not data. A trace runs visibly for 1.8 seconds, fades for another 65% of that time, and only draws already traversed segments. It stops when the item is hidden, powered off or has no usable data. No polling or background child process.

The left/right signals are opt-in by diagnosticEnabled and refreshEnabled; no automatic binding to real actions. Future owner-specific Hospital reporting and native telemetry integration can use this base after visual acceptance. No system-wide replacement or live deployment in this change.

The two complete supplemental LIVE and SCANNING F37 SVG studies are preserved exactly in the archive from [state artwork](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=cb7bc468-0bd3-41a2-b1c8-340f25e17083). The retrieved message ends in a partially returned additional SVG; it is not reconstructed or represented as recovered artwork. The runtime does not simulate any of these states unless explicitly put in illustrative preview.

## First CPU++ proof

The instrument is seated immediately beneath the existing managed header, scaled to its original 186x100 design geometry so its 8px telemetry rail reads. The original badge is replaced; the independent existing diagnostics and Reload keys remain during this first proof. Cyan left invokes the real MEMORY/SWAP scan diagnostics when that pane is mounted; unavailable elsewhere. Orange right calls the existing CPU++ refresh, respecting its busy gate; it does not trigger any new type of probe. Soul/Prism/Tesseract and all seven CPU++ modes keep their existing routes.

The mode projection reads: OVERVIEW CPU percent; KILL displayed target count; THERMAL selected temperature or fan RPM; SYSTEM selected resource reading, except MEMORY/SWAP uses its real scan badge; Favorites, ID Management, Settings retain existing Network reachability semantics (not a claim about those modes' health). Missing readings display the contextual tag plus UNVERIFIED. Only a read-only, bounded system percent history is eligible for a waveform; no artificial heartbeat is used. CPU++, root filesystem, and selected fixed percent metrics may trace the existing recorder; other kinds have no trace source yet. Thermal/fan, KILL, network, and memory scan status itself do not invent or accumulate a new history. When MEMORY/SWAP scan badge is live the trace, if available, uses the separately measured shared owner percentage for that resource. A subject change resets phosphor rather than carrying over the previous subject.

On the first CPU++ opening, the existing shared SystemTelemetry owner enables its 128-row, 6000ms gap session-local recorder, only while idle. If a worker is in custody, deferred existing refreshed and settlement-change callbacks retry safely. No timer, parallel collector, extra refresh, persisted telemetry, or baseline configuration is added. CPU++ reads the recorded successful contiguous suffix, capped at 64 points; gaps, failures and missing percent values are never bridged. Closing CPU++ stops its animation while preserving the shared bounded session history. Owner state and scope remain unchanged. No live restart or deployment from this patch.

[Original cuff/center interaction decisions](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=419b3659-58b2-4b3c-92ee-17ace03a5341) distinguish quick diagnostics, center full suite, and quick rescan. The center is display-only in this pilot; no fake suite or action. Independent keys remain until operator verification confirms replacement.

## CPU++ header seating // operator follow-through

One full-scale F37+T7A instrument now occupies the right-hand header extras
seat previously consumed by the duplicate DIAG and Reload keys. The ordinary
34px shared header, its other controls, and existing 198px rail remain unchanged.
The instrument extends into the reserved local rail; the cyan divider is
continuous outside its occupied span. Cyan left and orange right retain the
exact existing diagnostic and refresh handlers and availability gates; the
central display remains observation-only. The full-size instrument now sits
in the taller local pointer surface so both cuffs remain clickable. Native
verification covers default, compact, and large geometry and both actions.

### SYSTEM mode progressive instantiation

The CPU++ system/memory transition can synchronously construct two sizeable
local actuator/diagnostic panes as the subject changes. Native headless churn
at b75e89aba, with a synthetic telemetry owner and 100ms heartbeat, measured
380ms and 383ms for two particular mode/submode setter sequences (steps 3 and
10), and a maximum heartbeat gap of 1092ms in the instrumented baseline run.
Qt asynchronous incubation of those two existing loaders reduced the same
setter sequences to 52ms and 38ms in the matched candidate run. Overall
heartbeat maxima varied between runs (649–948ms in candidate runs), so this
is not evidence that all event-loop stutters have disappeared. Current-main
native verification after the Fluoroscope relocation completed 24 transitions
with a 798ms maximum gap and 37ms/38ms for the two setter sequences. Both
loaders keep their original view-scoped `active` condition, so departure/close
releases or cancels the pane, and controls become visible when Ready. The
fixture also verifies both are released on close, reopened correctly, and the
Fluoroscope cuffs remain functional. No persistent freeze or restart was
reproduced, and no live telemetry or host controls were modified.

### Header-plane seating correction

The entire 186×100 Fluoroscope is centered on the existing 34px header
control plane. Its top intentionally protrudes 21px above the visible
chassis; 12px of transparent top surface allows the artwork to remain
painted, without taking over the adjacent dock's input. The surface origin
is offset equally against the actual existing dock reservation; only the
physical screen edge can clamp it. The lower rail is now sized from the
canonical managed divider/body gap and 58px mode row rather than the former
198px fixed reservation. The navigation occupies the remaining left-hand
span and does not cross into the right-hand instrument seat. Native exclusive
dock tests verify the shared center (within 1px rounding), exact 10px divider
to navigation gap, and 8px horizontal clearance at all three widths.

### Painted-bottom alignment correction

The previous center alignment is superseded. The 186×100 design contains a
15px transparent viewBox tail below the lower telemetry rail. The shared
Fluoroscope now exposes its real painted bottom (85px at full design scale)
and CPU++ binds that edge to the mounted adjacent header close key's actual
bottom. The 32px local transparent reservation is offset against the real
exclusive dock; actual physical frame remains y79 under the 70px fixture
dock. At a physical screen edge, the surface clamps safely. The instrument
is mounted directly in the full local surface for its real cuff pointers.
Since its painted extent ends above the ordinary cyan divider, the divider
and seven navigation buttons regain their full width and canonical 10px body
gap. No shared header dimensions, artwork, owner actions, or renderer changed.
