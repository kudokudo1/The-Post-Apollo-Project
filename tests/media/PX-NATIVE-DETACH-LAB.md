# Native PX-6 / PX-7 detachment

The normal Hi-Fi launcher enables detachment. No launch flag or separate
configuration is required. The original opener is the control: **left-click**
still opens or closes the sidecar; **right-click** undocks the existing face.
Drag its **DRAG TO MOVE** nameplate, then right-click the same opener again
or click **DOCK** in the window. Each device can be opened independently.
If your compositor tiles the toplevel, use your existing toggle-floating
shortcut on that window. No Sway rules or global settings are changed.

The detached window says **PORTS STAY ON THE DECK**. Only the face moves;
the existing jack/cable artwork, connector hit targets, and audio routes
remain where they were docked. Nothing is disconnected or rerouted when
undocking. Right-click is ignored while the deck owns an active plug drag.
Closing the parent deck returns the faces to their dock. A native window does
not load until its opener is used to detach.

The optional `px-detach-lab.qml` remains available for a separate test
login, but is not needed for ordinary use. Native compositor input and
compact/wide appearance still need verification on Fedora/SwayPX.
