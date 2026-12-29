# Creation Station // Palette prototype

The workshop presents Hologram's canonical v2 thirteen semantic color roles. Each editable value is opaque RGB; the visible sliders and all three picker shapes share a single HSV state. Changes remain in the local unsaved draft, never in shared Colors, active themes, files, devices or material alpha. The palette is retained in that workshop's lifetime across mode changes and close/reopen. Other general modes remain blank, and Music inherits only the physical chassis.

## Isolated preview

From an isolated checkout of this candidate (not the live Quickshell checkout), use an existing PySide6 6.10.1 Python environment:

```sh
python3 scripts/creation/preview-palette.py
```

On the user's desktop this opens a normal Qt window with the actual owner-scoped QML and controls, without launching another Post Apollo shell, using the native fixture's tiny local LazyLoader stand-in. No settings, audio services, storage or system theme are mounted. Close the window to discard the temporary draft. For the cloud's software-backed screenshot or fallback, set `QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software` and pass `--capture /tmp/creation-palette.png`.

The native test clicks the real mode rail, swatches, all three HSV field geometries and the shared faders, verifies actual pixels and current hex, and checks isolation plus close/reopen. Pure JS tests cover hue wrap, exact palette round-trip and all three field inverses.
