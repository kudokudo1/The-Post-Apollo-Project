# Power // ordered app-owned pre-exit

The exact SwayPX #255 private native Brave 1.94.121 / Chromium 152
trial showed the compositor-first exit was a browser crash from its
session writer's perspective. Chromium's documented POSIX SIGTERM
handler calls SessionEnding; its own clean exit returned rc0 in the
native test and the two actual opaque XX receipts survived a cold
private compositor restart.

A Power process is not the parent of an ordinary Brave process. Linux
pidfd retirement does not provide non-child exit status. Thus this
integration is a separate opt-in launch owner, not a generic process
killer and not an adoption of a user's existing browser. There is no
new default, profile migration, browser extension, global signal, or
credential access. Launch only in the separately enabled and qualified
native trial, with exact canonical root-owned executable, app ID,
private native trial state directory and exact pinned Brave version:

    python3 -B scripts/power/brave_session_owner.py launch

It deliberately invokes only the fixed normal-profile Brave launch
flags for Wayland, native session management and native last-session
restore. If a mapped Brave instance already exists the launcher refuses.
Browser profile single-instance handoff to a background existing
process can make the launched child exit; that never admits the
other process. No profile lock, contents, argv, tab, title or URL field
is read. The existing native Sway get_tree transport carries ambient
metadata, but this adapter immediately projects only app ID, native
shell, PID and actual opaque receipt. It never accesses the other
fields or persists the raw tree.

The owner admits one runtime directory and one exact child. Private Unix
receipt binds peer and child UID, PID, proc start time, executing inode
and native session fingerprint. The Power coordinator verifies the
same exact child independently, then asks only its private supervisor
to end the exact set of mapped admitted windows. A fixed pidfd SIGTERM
is dispatched once after revalidation and a still-connected request.
Only that child's actual Wait status zero accepts the receipt. A
nonzero or timeout remains refused/uncertain; no auto retry or escalation.
No other process is signaled. Unknown or stale runtime is refused,
not deleted. The same-UID private socket is not a protected UC grant.

After an explicit confirmed Power Logout/Reboot/Shutdown, Pretty Kitty
checkpoint precedes the native Brave ending, and only verified results
advance the existing Power action. No admitted managed browser leaves
the ordinary path unchanged; an opted-in owner without valid receipts,
mixed identities, or admitted window with no owner blocks the automatic
exit for review. Cancel closes the request channel and prevents further
dispatch where possible and always suppresses late Power completion.
Once browser SessionEnding is dispatched, it cannot be undone; the
desktop remains running on failure/cancel, but that browser may close.
Retry/leave-without-save remains a deliberate explicit choice, never a
second signal after an attempted end.

The SwayPX trial currently exposes only *mapped* opaque identities. This
owner verifies true child rc0, not post-exit durable receipt readback.
Later exact cold restoration (separate SwayPX #255 witness and TimeW
receipt consumer) is the verified retention path. No compositor bearer
state file is read by Power.

Tests: real Linux pidfd and private Unix peer tests on synthetic children,
including foreign PID, cancellation before dispatch, nonzero, timeout,
exact rc0 and no repeat. Optional native test runs installed 1.94.121
with two private Wayland windows under disposable Sway; validates actual
child and actual clean rc0 before compositor exit, with *synthetic*
opaque receipt projection because the ordinary local Sway lacks #255.
The #255 independent pinned hosted native test provides actual XX
receipt retention/restoration. Neither test accesses user browser data,
kicks an active app, logs out, or activates the production trial.

No live integration or terminal/browser default is changed by this draft.
