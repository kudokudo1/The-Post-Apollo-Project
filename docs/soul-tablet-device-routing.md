# Tablet device routing — staged ownership

## Current implemented scope

CPU++ HardwareInventory is the sole bounded, read-only sysfs/udev device
discovery owner. Tablet-classified endpoint metadata exposes kernel pen and
pad button/axis capability IDs; it does not read /dev/input/event streams or
claim physical orientation, ring count, or observed presses. Current USB
topology identity is not a persistent hardware UUID.

Soul observes the actual Qt stylus/airbrush device and discrete side-button
signal delivered to its drawing viewport. Safe numeric session device IDs
separate mappings, and only observed side signals are editable per device.
Legacy Qt secondary/auxiliary defaults remain, with no asserted physical
top/bottom/center position. Tip drawing and mouse events are not routed to the
tablet mapping owner. Actions are the existing local owner verbs (undo, redo,
ink swap, hand, pencil), not commands. There is no persistent hardware ID or
global action grant. Synthetic native fixtures establish actual menu control
and dispatch, not a physical tablet qualification.

## Pad and macro routing — not yet active

SwayPX source at `7b5e3f65`, `sway/input/tablet.c` routes button, ring and
strip events through the wlroots tablet-v2 protocol to the currently focused
tablet surface. These are separate from ordinary Qt stylus mouse-compatible
button signals. Existing Sway input events are inventory/configuration
observations, not a tablet-pad action channel. No current Post Apollo Qt
pad receiver or SwayPX allowlisted macro route was identified.

Extend the native compositor pad handlers rather than open a competing global
evdev key logger. Enumerate exact current device identifiers and pad groups,
button indices, ring/strip counts and modes; retain normal focused-surface
forwarding unless the operator explicitly maps one control. Publish only
allowlisted semantic action dispatch for intentionally mapped events, not a
raw global key event stream. Use explicit device/profile scope, bounded
turn/step values, no arbitrary shell command or input injection, and cancel
on detach/revocation. A widget registration must name the actual local
owner action and its visible permission/scope; Forest/tool actions remain
separate from arbitrary external or protected operations. Persist only after
an operator confirms the verified profile identity. For keyboard-emulating
express keys, a source-specific compositor binding may be appropriate only
if the input device can be distinguished reliably.

## Display tablets and calibration — not yet active

The inspected SwayPX source implements `input ... map_to_output`,
`map_to_region`, and a libinput-gated six-value `calibration_matrix`; see
`sway/commands/input/`, `sway/input/seat.c`, and `sway/input/libinput.c`.
The matrix is reported by IPC where supported. Mapping a tablet input device
does not by itself enable, extend, mirror or identify a display output.
The existing CPU++ `services/display/SwayDisplaySettings.qml` owns output
observation but intentionally disables preview/commit until its native
guardian is qualified; `SwayDisplayModePreview.py` is the candidate bounded
test/apply/revert protocol. No actual mirror command was identified in the
inspected compositor output command set.

Keep this feature in CPU++ Input/Tablet and Screen owners, not a brush
profile. Offer actual output/region selection only from fresh compositor
inventory, exact input device identity, and explicit association for a
display tablet; do not infer a display by USB group name. Use the existing
screen owner for enable/extend or mirror only once supported and verified.
A four-corner procedure must collect actual device coordinates and target
coordinates on the selected output (normalized in its logical transform),
solve a bounded affine six-coefficient matrix, check residuals on the
fourth point and refuse singular/inconsistent results. Preview on a guarded
temporary transaction with known previous mapping/matrix, test output
and pen together, time out/revert on failure/disconnect, and read back
both mapping and matrix before explicit Keep. Unsupported matrix capability
must remain unavailable rather than presenting a fake position correction.
No host mapping, display activation or privileged setting was changed by
this slice.
