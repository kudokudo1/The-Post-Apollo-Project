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
