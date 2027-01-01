# Optional Quickshell tray registration identity

Target: exact upstream v0.3.2, commit `4f508be500dea6e5732cc3d50382a0048b17e7b1` (the operator's current Fedora COPR package is 0.3.2-1.fc44). The patch applies to Quickshell itself; Post Apollo does not replace or install the dependency automatically.

- The native StatusNotifierItem owner exposes its immutable watcher registration address and its actual D-Bus proxy service/path. Application-supplied Id/title/icon are not identity.
- A stock Quickshell build lacks these properties, so ordinary tray activation remains unchanged. With a qualified patched build, only an explicit click on the observed generic Chromium candidate attempts the local helper; a unique bus service and current watcher registration must be verified. The helper admits only the installed executable `/usr/lib/chatgpt/ChatGPT`, same user, stable process birth, same Sway socket, and exactly one visible mapped XWayland Chatgpt window with that PID; it rechecks the snapshot/identity immediately before focusing by exact con ID. Hidden/unmapped, ambiguous, unknown executable or replaceable names retain native Activate. An unknown after-send outcome is not retried.
- No extra polling, process launch for the app, external network, D-Bus activation probe, process management, application-content access, persistent credentials or changes to app internals. The workaround avoids activation of an already mapped window; it does not repair an unresponsive app renderer.

Review the native qualification workflow before considering a separately authorized compatible package rebuild. Quickshell uses Qt private APIs; build against the exact installed Qt release, retain normal COPR feature set for production, and don't substitute the intentionally minimal CI build as a desktop package. No live installation or restart is performed by this repository or the witness. The review patch is not an upstream submission.

## Optional PHONE same-connection notification binding relay

`0.3.2-phone-notification-binding-relay.patch` targets the same pinned
Quickshell v0.3.2 release, and is independent of the tray patch. It captures
the actual native Notify D-Bus sender through the server's QDBusContext
(similar to its existing SNI watcher), pins the tracked notification's exact
revision and source, and adds a single narrow read-only QML action:
`Notification.beginPhoneBindingReview()`. This action is **not enabled by
the current production Phone UI**, never sends a message and never exposes
raw binding or handle to QML/history. It refuses replaced/closed/reloaded
cards, spoofed app-name/hint-only notifications and inconsistent unique owners.

The action opens only the fixed root-owned
`/run/post-apollo/phone/notification-relay-v1.sock`, a Linux Unix SEQPACKET
endpoint (root must own the ancestors, users cannot modify them, socket
must not be world-writable). It requires root peer credentials, exact
socket-origin pidfd, per-packet credentials, bounded canonical JSON, and
no received FDs or truncated packets. If the independently authenticated
Phone host accepts that request and returns its fresh challenge, the native
relay calls BlueFerry's exact `ResolveNotificationReply(uss)->s` on
**the same Qt D-Bus session connection that owns the notification server**,
directed to the original BlueFerry unique sender. The native relay rechecks
the exact card revision, owners and live source on callback and sends the
private result only back to the same root peer. No generic D-Bus entrypoint,
new native daemon listener, subprocess or write action is introduced.

Post Apollo `PhoneNativeRelaySession` provides the matching protected-host
wire exchange with the existing canonical C3e kernel evidence primitives
(socket-origin pidfd and SCM_CREDENTIALS, exact one-packet framing, rights
cleanup); it creates no listener or production authority. The installed
host must additionally authenticate actual signed native release/process/
active seat, provider/handset enrollment, and independent current C3e
custody before forwarding a custodian challenge. Root UID, exact transport
and native readback alone do **not** authorize a send, issue a grant or prove
the independent signer. C5 exact human consent and durable original spend/
recovery remain separately required.

The hosted native workflow builds the pinned source against the Fedora Qt
SDK and exercises the actual same-connection provider call, false native
sender, and replacement during a pending readback, through a temporary
private bus and deliberately synthetic root peer inside the CI container.
The local Python host protocol tests exercise the real kernel seqpacket
credentials, pidfd, inherited-fd sender refusal, fd cleanup, and exact
one-use exchange; native C++ build is not asserted until hosted CI passes.
Neither patch, protected socket, package rebuild nor live app activation
has been installed or authorized by this review.
