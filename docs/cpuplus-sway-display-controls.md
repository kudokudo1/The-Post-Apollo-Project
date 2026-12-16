# CPU++ Settings → Screens

Post Apollo's bar output and the compositor's monitor layout are two different settings.

| Section | Owner | Meaning |
| --- | --- | --- |
| Post Apollo bar display | ShellDisplaySettings | Which output carries the top and bottom bars. Saved locally. |
| Sway display | Sway/SwayPX | Connected output, position, current resolution/refresh, and scale. Never saved to Sway config by this panel. |

The Sway section reads live output inventory only on request. Draft controls are local until a transactional backend is qualified. The existing Tesseract output observer remains read-only and is not a write route.

## Before enabling Preview

- Re-read the connected output and its supported modes at the compositor boundary. A draft is not authority, and no free-form command, unadvertised mode, or shell interpolation is accepted.
- Test the requested configuration against the compositor's current output serial, then apply only if it is still current. Sway's wlroots output-management protocol is a candidate for testing and rejecting stale configurations; a plain IPC command sequence is not an atomic test-and-apply.
- A short preview must have a working rollback outside the settings pane. Verify timeout and Quickshell exit, hot unplug, failure to apply, and a concurrent external layout change; fail closed instead of overwriting someone else's change.
- Keep commits only the session preview. Revert restores the pre-preview state if it is still safe. Saving a permanent Sway configuration is a separate feature.
- Stage Director remains the owner of window/widget placement. This screen route is for physical outputs and does not grant Stage Director or CPU++ a new general command capability.

## Mode-only transaction

The guarded transaction policy and a disposable compositor-shaped fixture live in
`services/display/SwayDisplayModePreview.py` and its adjacent test. This is not
a live backend: the UI continues to report preview unavailable. The transaction
uses a same-session preflight snapshot, supports only uniquely advertised mode
tuples for an already-enabled output, checks test vs. apply for staleness, and
requires exact post-apply readback for all heads. A 15-second private decision
channel accepts Keep or Revert. Loss of the UI endpoint causes a restore attempt,
but any newer serial or changed topology refuses restoration (including a change
away and back). Keep changes only the compositor session. No files are written.

Before enabling in production, build and audit the native transport with generated
`wayland-scanner` bindings to wlroots output management v4 (adaptive sync), preserve
all head attributes, bind readback to the specific successful apply, and qualify
on a disposable compositor with at least two advertised modes. SwayPX also stores
per-head configuration from a successful generic output-management request. An
unchanged visible position is not proof that automatic placement is unchanged;
supplying coordinates for every head can replace automatic placement with fixed
positions. A logically enabled head can also be powered off. Qualify these
concepts separately; if the whole-layout protocol cannot preserve the original
policy, use a narrowly scoped compositor-owned transaction instead. Prove unchanged
other outputs, refusal after an intervening serial, timeout, UI process exit,
manual Keep/Revert, and hot unplug. If the transport cannot establish mutation
ownership reliably, leave it unavailable. A plain `swaymsg output` command or
wlr-randr apply alone is not a replacement.
