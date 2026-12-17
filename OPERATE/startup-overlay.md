# Optional Post Apollo startup overlay

The ordinary desktop login and restart script do **not** use this experiment.
To start a new Quickshell instance explicitly under Wayland, with no instance
for the same config already running:

```sh
python3 ~/.config/quickshell/scripts/startup_overlay.py
```

The upper-right overlay uses the Notifications toast chassis and the Omnitrix EnergyProgressFace look. Its moving bar
shows activity, not an estimated percentage. Its stopwatch measures elapsed
monotonic time. The completion line reports time from spawning Quickshell to
both top and dock buffers. This is a rendered-buffer boundary, not proof of
physical monitor scanout, network completion, or lazy widgets being open.

The overlay never restarts or kills Quickshell. On missing GTK/layer-shell it
starts without an overlay. If the overlay does not paint or times out, it
leaves the shell running; missing receipts do not claim readiness. The private
readiness socket is per launch. The helper must be a direct child of the exact
Quickshell process, in the same PID namespace, with that launch's token. The
ordinary shell does not load the witness.
