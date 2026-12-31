# CPU++ Tablet mapping and calibration — review candidate

The CPU++ Settings Tablet category now has one demand-scoped, read-only
compositor inventory owner and three bays: target display/region, exact tablet
tool selection, and mapping/calibration review. A region draft is constrained
to the selected active logical output. No output enable/extend/mirror or input
configuration is changed by selecting these controls.

Four-corner calibration opens a full-screen temporary surface on the explicitly
selected real display. It is currently admitted only for one observed tablet
tool with a verified explicit mapping to that same normal-orientation output,
and an actual libinput calibration matrix. The first stylus contact identifies
the local Qt session device; all subsequent contacts must use the same one.
Mouse input cannot contribute samples. The four normalized points are fit to
an affine correction, rejected on singularity or excess residual and composed
with the existing calibration matrix. Review stages the six values only.
Changing the selected device/output or closing the CPU++ instrument cancels
the surface; geometry changes invalidate captured points.

The native compositor prerequisite is [SwayPX #249](https://github.com/kudokudo1/Post-Apollo-SwayPx/pull/249).
It adds exact explicit mapping receipts (single-seat effective mapping,
device incarnation/generation, output generation) and a compositor-event-loop
compare-and-set command through the existing input configuration owner.
Older or unverified mapping replies fail closed, and the native private
headless witness refuses a fabricated tablet identifier.

The Post Apollo private transport uses a single owner-provided Sway IPC
socket, bracketed readback and the dedicated generation-bound command;
it never reconnects, reads raw input or falls back to general commands.
The independent guardian accepts the exact session snapshot, checks mapped
output/region/matrix and readback, and reverts on cancel, timeout or
decision-channel disconnect if the preview still belongs to it. Ambiguous
apply/readback and concurrent device/output changes are explicit unverified
states, not grounds to overwrite newer configuration.

Production Apply stays disabled: no independent native physical-device
guardian is registered. The current automatic/default mapping cannot be
restored exactly by generic Sway commands, so the guarded candidate refuses
it. Rotated calibration, initial unmapped setup, output activation/mirroring,
hardware-specific control labeling, and positive physical-device qualification
remain separate work. Synthetic private IPC tests establish the full
solve/preview/rollback mechanism; actual native Quickshell tests establish
CPU++ selection, local region editing, four-corner capture policy, Review and
Cancel, not physical pen hardware. No persistent host configuration, live
display activation or compositor restart is included.

## Positive private native witness

A separate disposable SwayPX test binary was built by temporarily inserting
a single static wlroots `wlr_tablet_init` device named "PA Synthetic Tablet"
and emitting its backend `new_input` after headless backend start. That
temporary source edit was restored immediately and is not part of the
production-draft binary. Start it with two HEADLESS outputs, private
runtime/home, and exact config `input "0:0:PA_Synthetic_Tablet" map_to_output
HEADLESS-1`. The independent test `verify_private_sway_tablet_mapping.py`
accepts only a private fixture socket under /tmp/pa-tablet-synthetic.*.
Actual IPC source receipts, generations, full-output preview/revert, region
Keep/readback, and final restoration passed. The synthetic wlroots device
does not expose a physical libinput matrix; physical calibration remains
unqualified. This positive mapping witness is distinct from the synthetic
matrix protocol test and actual native UI fixture.
