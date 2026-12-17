# Optional Post Apollo startup overlay

The ordinary desktop login and restart script do **not** use this experiment.
To start a new Quickshell instance explicitly under Wayland, with no instance
for the same config already running:

```sh
python3 ~/.config/quickshell/scripts/startup_overlay.py
```

The upper-right overlay uses the Notifications toast chassis and the Omnitrix EnergyProgressFace look. Its fill advances only when Quickshell starts, its desktop configuration is
initialized, and its first surface draws. It reaches 100% only after both
the top bar and dock submit a frame on the chosen display. It displays the
completed frame for about 220 ms without intercepting input or holding up
the running shell, then dismisses. The overall percentage represents milestones, not elapsed time. The panel
count is measured separately. Quickshell does not report a per-widget or
per-service percentage while compiling configuration. Its
stopwatch measures elapsed monotonic time. The completion line reports time from spawning Quickshell to
both top and dock buffers. This is a rendered-buffer boundary, not proof of
physical monitor scanout, network completion, or lazy widgets being open.

The overlay never restarts or kills Quickshell. On missing GTK/layer-shell it
starts without an overlay. If the overlay does not paint or times out, it
leaves the shell running; missing receipts never display 100%. The timeout
reports the last authenticated milestone. If a static panel drew before
its target output became known, the optional witness asks Qt to draw one
more frame after that panel is mapped on the intended output. The private
readiness socket is per launch. The helper must be a direct child of the exact
Quickshell process, in the same PID namespace, with that launch's token. The
ordinary shell does not load the witness.

## Startup diagnostics

Click **DETAILS** while the loading card is visible to open its startup timeline.
Launch, QML configuration, Top Bar and Bottom Dock have independent completion
rows. An unknown task denominator is labeled RUNNING rather than showing
a made-up percentage; its bar fills once that task has a verified result.
Times measure elapsed wall time to verification and can overlap. They are
not a breakdown of CPU time, and the optional menu never loads lazy widgets
or guesses which widget the QML compiler is working on.

Opening details keeps the card after success or failure; click **×** to close
it or **COLLAPSE** to return to the usual direct dismissal. The launcher
always continues independently. The compact card only takes clicks on DETAILS,
and the expanded card does not take input outside its bounds. No diagnostic
report is saved to disk.
