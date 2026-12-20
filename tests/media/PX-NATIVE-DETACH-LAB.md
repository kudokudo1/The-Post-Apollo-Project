# PX-6 / PX-7 native detachment lab

**Draft for a separate test login.** This is a shell-layout experiment, not
a detached audio patchbay. Do not use it during an active recording, playback,
or patching session.

1. In the other Sway/SwayPX login, make a separate checkout of the draft branch:
   ```sh
   git clone --depth 1 --single-branch --branch dot/hifi-px-native-detach-lab \
     https://github.com/kudokudo1/The-Post-Apollo-Project.git "$HOME/post-apollo-px-detach-lab"
   cd "$HOME/post-apollo-px-detach-lab"
   ```
2. Run the **separate** config, leaving the normal configuration intact. If another
   Post Apollo deck already runs in that test login, close only its Hi-Fi panel first.
   ```sh
   lab_data="$(mktemp -d)"
   XDG_DATA_HOME="$lab_data" qs -p "$PWD/px-detach-lab.qml"
   ```
3. Right-click the original PX-6 (right) or PX-7 (left) opener. The panel
   should appear as a separately managed native window. If Sway tiles it,
   focus that window and use your existing **toggle floating** shortcut
   (normally **Super+Shift+Space**). This lab never edits Sway rules.
4. Drag the dedicated **PX / DRAG TO MOVE** nameplate. Right-click the
   same original opener, or click **DOCK** in the detached window, to
   return the same face. Left-click still opens/closes its docked panel;
   left-clicking its opener while undocked closes it and returns ownership
   to the deck. Press Ctrl+C in the initiating terminal to stop the lab.
5. Try each face alone and both at once, without starting recording or sound.
   Note whether a visual control keeps its value when undocking/redocking,
   and whether moving the toplevel affects only that window.

The lab reuses both real sidecar faces and their existing controller objects.
The jack/cable artwork, shoulder controls rendered as siblings, connector hit
targets, and coordinate authority **remain at the dock**. Don't use the lab to
verify plugging, audio routing, or cords following detached panels. Native
mapping/pointer input, compact/wide rendering and movement have not yet been
run on Fedora. The normal shell does not enable this lab.
