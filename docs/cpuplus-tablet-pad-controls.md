# Tablet pad semantic control profile

CPU++ Settings → Tablet → Tablet Pad Controls. Discover uses the native
SwayPX pad capability receipt (not raw evdev). Select an exact device and
reported group/mode, then choose a registered action for each button, or
negative/positive step of a ring or strip. Visible controls use neutral
hardware indices because physical top/bottom/center and orientation cannot
be inferred from generic metadata. No default mappings. Changes remain local
until explicit Arm Profile. Disarm/Close Session releases the single private
IPC connection; closing CPU++ does not terminate an intentionally armed global
profile. Shell exit, device removal and owner disconnect revoke it.

Supported verbs are the existing `controlMenus` owners: Tasks, Social,
Finance, Notifications, Apollo Hub, Clock, Weather Station, Media, Git and
Hospital. Their actual existing menu toggles are shared with ordinary global
keyboard shortcuts. No task write, external action, protected operation,
shell command, arbitrary macro text or raw input capture is supported.
Future Forest actions or macro sequences must register actual bounded owner
verbs separately. This session profile is not automatically persisted or armed.

The native prerequisite is [SwayPX #250](https://github.com/kudokudo1/Post-Apollo-SwayPx/pull/250),
stacked on #249. The native compositor admits exact pad incarnation, advertised
group/mode/control and an allowlisted action. Ambiguous identifiers and stale
incarnations refuse. A single configuring IPC socket receives only action IDs
with profile generation and sequence (plus explicit revoke). No public pad
event subscription. Mapped button presses/releases are consumed once; unmapped
controls retain ordinary Wayland forwarding. Ring/strip controls use bounded
24-degree/0.15 normalized steps and a 120ms action interval; active gestures
are pinned to the original profile generation. Mode changes, disarm, and
device detach do not replay old actions.

Actual native headless synthetic wlroots fixtures verified buttons, ring,
strip, wrong mode, repeated press, exclusive owner, disarm and owner generation
advance, unplug and stale incarnation refusal. The Post Apollo native fixture
opens actual CPU++, chooses the observed pad and exact menu action by physical
mouse pointer, confirms mode switching preserves the draft, arms it, and
receives the native pad action through the private bridge. The existing actual
Notifications Hub owner opens once; duplicate/wrong-mode/unmapped controls do
not toggle it again, and unplug revokes the session. This does not qualify a
physical tablet or a focused third-party Wayland client's visual forwarding.

To repeat the end-to-end fixture, build the disposable synthetic compositor
described in SwayPX `tests/tablet/README.md`. Start it in a private runtime
with a headless output and no host device capture. Copy
`tests/fixtures/TabletPadActionNative.qml` to a temporary fixture at the
repository root and run Quickshell only against the private WAYLAND_DISPLAY
and SWAYSOCK. Never point the fixture at the daily compositor.
