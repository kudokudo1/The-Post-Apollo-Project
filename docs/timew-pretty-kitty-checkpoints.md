# Time Machine / Pretty Kitty checkpoint owner

An explicit full desktop SAVE or MARK calls the optional installed Pretty
Kitty owner only after the desktop checkpoint is durably read-back verified.
The desktop checkpoint UUID is the owner's immutable Mark identifier.
A CUSTOMIZE selection never captures all terminal windows behind that selection.
The active private owner must be available; an unmanaged Kitty is unchanged.

RESTORE selects the exact owner's Mark before desktop relaunch, after the
existing checkpoint and interrupted-action recovery guard have passed.
This queues the Mark for the next managed Kitty launch, not a forced restart
of an open terminal. Missing marks are reported rather than represented as
restored. A standard unmanaged desktop launcher does not consume this queue.

The separately reviewed Pretty Kitty owner is required; this patch neither
installs nor activates that owner. It saves ordinary default-shell tab layout
and directories; it does not capture terminal text or guarantee arbitrary
foreground commands, Kitty scrollback, or Zellij resurrection. Terminal
session contents remain private to the owner (local unencrypted mode 0600).
Time Machine never reads the contents, passwords, window names, commands,
or sockets. It receives only the UUID-bound receipt via a fixed bounded
helper invocation. An optional terminal failure does not undo a successful
desktop Save or trigger retry. No live session or logout is exercised here.
