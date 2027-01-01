# Full shell / native click qualification repair (2027-01-01)

The earlier hosted run 53163949510 failed during Sway Popen with EPERM
before it created private Wayland/IPC sockets; no comparative or pointer
result is valid. Fedora's installed Sway 1.11 on the independent
private native diagnostic host carries `cap_sys_nice=ep`. Dropping every
bounding capability can refuse execution of that file before the process
starts. The test-only staged executable was verified byte-identical
(SHA-256 `4a5cb264150663eb4c817c3c7638507d95ddd534662c171c78d8ed6f017d3f4d`)
with no file capabilities and actual Sway version execution. The Docker
image now stages that copy, leaves installed Sway untouched and retains its
existing runtime cap-drop ALL / no-new-privileges / network-none policy.
The hosted successor needs to pass the actual profile; this is corroborated
mechanism, not a claim the previous hosted environment has been reproduced.

Private native bubblewrap profile, exact application source
`c785c9b1b1351c95bf47ccd8894dcde1f1ab9074`, Fedora Qt 6.11.2
RHI/OpenGL software renderer, actual headless Sway, read-only archived QML,
private PID/network/mount namespace, network only loopback, synthetic
two-commit Git fixture and XDG/bus, no host home or sockets:

- The original signal-only click hook reported 50s deadline despite
  actual one-second passive samples proving built/mapped assigned owner
  and visible controls by sample 1, actual first rendered controls flag by
  sample 2, exact local fixture publication by sample 3.
- A bounded click-trial-only 25ms sample of the SAME real owner flags,
  alongside existing signal observations, produced exact native receipts.
  It does not open, mount, refresh, render or manufacture data; it stops
  when both observed conditions arrive. No no-click timing path changes.
- The independently qualified copy using the repaired runner, pointer
  compilation preflight and actual capability-free Sway also passed.

| Trial | Real event-loop to both rails | Release to dock handler | Handler to actual controls frame observed | Handler to exact fixture data observed |
| --- | ---: | ---: | ---: | ---: |
| Native investigation with repaired sample | 5156 ms | 1 ms | 3334 ms | 3673 ms |
| Native repaired runner, cap-free Sway, same private profile | 5195 ms | 1 ms | 3025 ms | 3591 ms |

Both observed the actual 100% GTK terminal frame and authenticated handoff.
The 25ms periodic observation may lag the real receipt and is not used as
a claim of exact paint completion timestamp. No production performance
improvement is claimed. These trials are not the hosted old-source paired
baseline/glow comparison; that remains unqualified until its own actual
workflow runs. No live user shell, compositor or repository was modified.
