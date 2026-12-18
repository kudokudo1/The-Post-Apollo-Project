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
Dock both report 100% on the same output. There is no timeout: the bar keeps
following the load however long Quickshell takes. The card stays up after
loading; click **༒** to close it. Its stopwatch stops when loading ends.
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

Quickshell does not report a per-widget percentage while compiling its
configuration, so the configuration step is a single milestone.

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
Once the overlay is closed, the helper reports it gone and the witness stops.
The private readiness socket is per launch. The helper must be a direct child
of the exact Quickshell process, in the same PID namespace, with that launch's
token. The ordinary shell does not load the witness.

The compact card only takes clicks on DETAILS and ༒, and the expanded card
does not take input outside its bounds. No diagnostic report is saved to
disk.
