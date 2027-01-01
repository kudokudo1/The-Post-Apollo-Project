# Full-root startup attribution: offline qualification harness

The prior native minimal A/B in #6382 found no meaningful rail acceleration
from deferring the first process collector. The operator's ordinary shell
logs still show roughly 19–24 seconds between the first QML event-loop turn
and the two rendered rails. A full-root isolated comparison is necessary;
minimal component timing cannot attribute that gap.

The hosted workflow is **not** a desktop deployment. It builds a Fedora 44
Quickshell runtime image using the existing package/COPR contract. Each trial
runs an unprivileged, network-disabled Docker container, with private PID and
IPC namespaces, no host credentials, Sway/Wayland socket, system D-Bus,
DRM or audio access, a read-only exact source tree, bounded memory/PIDs and a
fresh private XDG home. Existing `POST_APOLLO_AUTO_WIDGET_HOTKEYS=0` prevents
its setup side effect. No prewarming or personal saved layout exists. The
actual provider owners see offline/unavailable states; no fake account
responses or alternate shell root are substituted. Package provisioning is
separate from the network-disabled runtime.

The exact baseline is the instrumented full shell from #6380,
`42f0550bc530d2b262b9e25c850e695302635672`. The candidate is the same entire
source with **only** the three reviewed shared-glow files from #6382,
`3267e1d732173bc338946c2cc9100545e0207c55`. Three alternating paired cold RHI
trials start the actual `scripts/startup_overlay.py` owner on real private
headless Sway. They must show both the measured terminal GTK frame and the
actual Quickshell coordinator's event-loop and top/bottom frame checkpoints.
A fallback, missing dependency, partial renderer or failed output mapping
is a failure, not performance evidence. A software diagnostic is separate
if the first full RHI trial cannot qualify. No unqualified trial enters
paired medians. The CI hardware/software GPU and offline providers differ
from the operator's machine, so only controlled same-environment comparisons
are meaningful; absolute host acceleration is not assumed.

A separate candidate pass enables native Qt scene graph timing. Known frame
polish/sync/render/swap diagnostics are summarized only if the renderer
actually emits them, and that extra-instrumentation pass is not mixed into
paired medians. Startup marks remain actual completion/mapping/frame
checkpoints, not invented exclusive per-widget durations. Unusual gaps can
then be narrowed to native assignment, mapping, scene rendering, or owner
work; a remaining unexplained synchronous interval needs a QML profiler
recording in a qualified private full shell.

The **separate Git first-click trial** creates a synthetic Git repository
in its private HOME (two local commits, no remote, no gh/account connection).
Only its disposable source copy adds observation hooks. The actual dock's
owner-calculated face is sampled after the real rail gate, while Git is
still cold. The existing private Wayland virtual pointer injects a normal
left click after the actual startup terminal frame. It timestamps pointer
release and observes the actual dock handler, the widget's first usable
controls frame and exact local fixture data readback; it rejects duplicate
handler, noncold host and missing actual fixture identity. No production
click handler, screen selection or discovery route is replaced. If the
actual GitW cannot mount on the private headless output (e.g. a hardcoded
physical output), that is recorded as a real qualification gap, not a
simulated success. The no-click baseline never seeds a repository or uses
these hooks.

Only fixed timing records, bounded QML type/module names and aggregate
warning counts leave the container in the artifact. No raw shell logs or
provider payloads are retained in the GitHub artifact.

**Status:** harness and parser/source-hook syntax verified locally. Full
Quickshell/GTK/Sway native execution requires the new hosted workflow; the
cloud execution environment has no Quickshell, Sway or Docker. No full
native improvement or first-click time is claimed until that workflow
qualifies. The operator's live desktop is not restarted or modified.
