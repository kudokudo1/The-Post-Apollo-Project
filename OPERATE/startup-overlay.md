# Optional Post Apollo startup overlay

The ordinary desktop login and restart script do **not** use this experiment.
To start a new Quickshell instance explicitly under Wayland:

```sh
python3 ~/.config/quickshell/scripts/startup_overlay.py
```

If an instance for the same config is still running (for example, one that
`exec_always ... pkill -x quickshell` has only just signalled), the overlay
waits up to 15 s for it to exit before it starts the new one. If it never
exits, the bar turns red with "Quickshell already running // not started".

The upper-right overlay uses the Notifications toast chassis and the Omnitrix
EnergyProgressFace look. The main bar follows measured progress only:
Quickshell started (10%), configuration initialized (30%), then each rail's
own percent (30% each). It reaches 100% only when the Top Bar and the Bottom
Dock both report 100% on the same output. The readiness watchdog records an incomplete report after 10 minutes; it is not a notification popup timer. The bootstrap card closes at the measured terminal state. The resulting **APOLLO // STARTUP** notification is retained in Notification Hub (Apollo/System); its central popup lifetime defaults to 60 seconds and can be configured in Notification Manager → APOLLO / RELOAD POPUP DURATION. Click **༒** to hide the bootstrap without canceling measurement or opening another popup when the result arrives. Its stopwatch stops when loading ends.
This is a rendered-buffer boundary, not proof of physical monitor scanout,
network completion, or lazy widgets being open.

## Rail progress

The witness in Quickshell measures each rail as four observed milestones,
25% each:

- **Built**: the rail's active Loaders are Ready. The share is partial while
  asynchronous Loaders are still loading.
- **On output**: the panel is assigned to the target output.
- **Mapped**: its backing window is visible there.
- **First frame**: a frame was swapped on that output after mapping.

During a synchronous event-loop stall the external overlay can only show its
last acknowledged snapshot; it does not fabricate per-widget motion.
Quickshell does not report a reliable per-widget percentage during synchronous
configuration, so the configuration step remains one milestone. The *widget
callback count* next to the bar is separate: 26 resident widget/dock/host
completion callbacks, plus output assignment, mapped surface, event-loop,
first-frame and both-rails checkpoints. Explicitly requested Git/Finance
prewarm can appear as a separate mounted checkpoint; a resident lazy host is
not a mounted widget. Ordinary on-demand opens and App Control's post-rail
compile-only preparation are not startup credit.

The shared coordinator observes each allowlisted checkpoint once and uses a
native monotonic timer, with zero at the first observed QML checkpoint. These
are timestamps of callbacks, not per-widget construction duration, CPU time,
physical scanout or exclusive intervals. Compare successive checkpoints to
identify which phase needs a narrower measurement. First observed mapping and
frame marks may precede a later output remap; the bar still verifies the final
output independently. The ordinary shell emits bounded `STARTUP_MILESTONE`
log lines with no user paths, names or contents. The explicit overlay adds
this same ledger to its existing authenticated receipt; the retained startup
notification lists every observed checkpoint and measured relative time.
Older version-1 receipts remain supported.

## Fail state

The bars use EnergyProgressFace's failure phase: the ink and the chassis line
turn red.

- **A rail fails** when one of its active Loaders reports Error. That rail's
  bar and the main bar turn red, and the line names the rail ("Bottom Dock
  failed to load"). The other rail keeps loading and reporting.
- **Quickshell fails to load** when it exits before both rails are ready (for
  example, exit 255 on a configuration error). The main bar turns red with the
  exit code, and so does every row that had started but not finished.

## Startup diagnostics

Click **DETAILS** to open the timeline and **COLLAPSE** to return to the card.
Launch, QML configuration, Top Bar and Bottom Dock each have a bar, a percent
and the elapsed time to verification. Times can overlap, and they are not a
breakdown of CPU time. The optional menu never loads lazy widgets.

## Safety and delivery

The overlay never restarts or kills Quickshell; closing it leaves the shell
running. On missing GTK or layer-shell support it starts without an overlay.
If the overlay does not paint within 1 s, Quickshell starts without it.

The witness sends snapshots (configured flag plus both rail percents) through
a one-shot helper. A snapshot that the overlay does not acknowledge within
2 s, for instance because the desktop is busy, is sent again with backoff.
Manually closing the bootstrap hides it while the same witness keeps measuring. The terminal receipt is written only once, before the wrapper closes; the helper stops when the measurement terminates.
The private readiness socket is per launch. The helper must be a direct child
of the exact Quickshell process, in the same PID namespace, with that launch's
token. The ordinary shell does not load the witness.

The compact card only takes clicks on DETAILS and ༒, and the expanded card
does not take input outside its bounds. Terminal receipts are temporarily held in a bounded owner-only startup state spool (including failures when no shell is available); the regular Notification service imports them by generation and acknowledges the exact persisted history record. The spool is deleted after acknowledgement or explicit source BLOCK/history-disabled policy. No ordinary unmeasured startup is reported as ready.
