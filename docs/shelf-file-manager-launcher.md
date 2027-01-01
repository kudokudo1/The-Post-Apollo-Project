# Use Post Apollo Credenza to open local folders

Credenza opens its existing **Files** view, not a second window. Reload Post Apollo
with the updated source first. Test with `qs ipc call credenza openFiles`.
The launcher needs a running Post Apollo Quickshell instance reachable by the
same `qs ipc` command used for Post Apollo's other widget shortcuts.

From the project root, install the launcher for your account:

```sh
install -Dm755 scripts/credenza/credenza-open "$HOME/.local/bin/credenza-open"
ln -sfn credenza-open "$HOME/.local/bin/shelf-open"
install -Dm644 config/desktop/post-apollo-shelf.desktop "${XDG_DATA_HOME:-$HOME/.local/share}/applications/post-apollo-shelf.desktop"
"$HOME/.local/bin/credenza-open" "$HOME"
```

Check `command -v credenza-open` in your desktop session. If the desktop session
does not have `$HOME/.local/bin` in PATH, edit the desktop entry's `Exec` to
use the actual absolute launcher path, leaving `%u` in place.

When ready, record the previous default and then pick Credenza:

```sh
xdg-mime query default inode/directory
xdg-mime default post-apollo-shelf.desktop inode/directory
xdg-mime query default inode/directory
```

Use the desktop's **Open With** or `xdg-open "$HOME"` to test. Nautilus or
another existing file manager stays installed; files other than directories
keep their existing handlers. The launcher accepts one local directory or a
local `file:` URI, not remote URLs or symbolic links. The provider still shows
its normal error if a directory disappears or cannot be read.

In Sway, replace the existing Super+Shift+F binding rather than adding a
duplicate. For the response without a directory there is no wrapper needed:

```sway
bindsym --no-repeat Mod4+Shift+f exec qs ipc call credenza openFiles
```

Apply the Sway config only when ready. To undo, restore the old binding and
set the previous desktop ID back with `xdg-mime default PREVIOUS_ID inode/directory`.
Once restored, remove only the installed `credenza-open`, optional `shelf-open` alias and
`post-apollo-shelf.desktop` files if you no longer want the launcher.

The original desktop filename and IPC target `shelf` remain stable so existing file-manager defaults, window geometry, and external shortcuts still work.
