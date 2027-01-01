# Ordinary TimeW: exact duplicate floating windows (same compositor session)

With SwayPX mapped-window lifetime support (SwayPX PR #254, pinned native
qualification), a fresh explicit Machine SAVE can store opaque receipts for
complete duplicate-app floating groups. STORED → RESTORE can return each
still-mapped exact window to its saved logical outer rectangle. Extra same-app
windows are left alone; no replacement is guessed by position, focus, title
or URL. A missing original, restart, missing producer or mixed/tiled group
refuses before any group mutation. Existing unique-app behavior remains.

The optional SQLite sidecar is atomic with the existing v1+v2 checkpoint.
It stores only opaque compositor-session and mapped-window hashes plus the
existing app/window keys, not raw PIDs, transient native ids, window titles,
browser addresses or tab contents. Every move uses the existing journal and
exact rectangle readback; commands use the verified original Unix peer.
This is runtime continuity, not app-owned durable identity or UC authority.
A fresh Save after a qualified SwayPX deployment is required; old records
continue to restore unique apps as before. No duplicate cold relaunch,
cross-login window matching, browser session/tab restoration or permission
change is implied.
