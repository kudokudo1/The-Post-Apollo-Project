# Browser body-image acquisition: native receipt review

Current Post Apollo already places a real verified media preview below the
notification title, left of the message. It retains typed media and bounded
native preview bytes; creator/contact portraits are distinct from body media.
No old notification with only text or an expired path can yield absent pixels.

## Why ordinary Chromium/Brave web notifications differ

The upstream Chromium Linux notification bridge
([source](https://chromium.googlesource.com/chromium/src/+/main/chrome/browser/notifications/notification_platform_bridge_linux.cc),
`WriteNotificationResourceFiles`, `SendNotify`) copies a large image only if
the server advertises `body-images`. It appends an image element containing a
temporary file URI to the body, and exposes a separate small icon via
`image-path`. The browser's default action is a callback, not an exact
video URL. Post Apollo advertises `imageSupported: true`, not
`bodyImagesSupported` (default false). Quickshell's
[Notification API](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Notifications/Notification/)
does not expose an authenticated D-Bus sender credential or attachment receipt.
App name, desktop entry, origin and hints are untrusted application data.

Do **not** flip the capability alone, make the body RichText, fetch a
remote thumbnail from a title, or use an arbitrary local URI as Image.source.
In particular, a genuine Chromium message may include web-authored text
that looks like an attachment element. Authentication of the browser process
alone is insufficient to authenticate arbitrary resources from its body text.

## Proposed integration boundary (not installed/activated)

There is no Post Apollo-owned Quickshell fork in the connected repository
inventory. This proposal is review material for a future native extension,
not a second daemon or a change to the current acquisition behavior.

1. Native NotificationServer binds the original D-Bus unique sender and
   kernel UID/PID (via D-Bus daemon credential methods), original event ID
   and generation before dispatch. Verify admitted browser executable identity
   and retain its native event lease; do not accept copied appName/hints as proof.
2. Browser-side explicit typed content-media receipt is preferred: exact
   provider event, role, bounded PNG bytes, and separate optional creator-icon
   bytes / verified video destination. No exact video ID means no guessed
   URL. Keep the existing source-owned default callback.
3. A future compatible Chromium temporary-resource receipt must additionally
   prove its exact origin within the browser's resource-writing operation.
   Modern Chromium stores logo/icon/image as siblings in a private generated
   directory; only exact authenticated `image.png` with matching resource
   receipt may be read. Do not infer ownership from a filename or directory
   name or permit the sender's body to select arbitrary files. Older Chromium
   versions that do not expose such exact ownership must refuse.
4. While the same native event is valid, acquire once using directory and
   file descriptors (no symlink following, regular file, expected local
   UID, private directory, bounded byte length and PNG dimensions, validated
   decode). Do not persist or reopen a source path. Bind returned bytes to
   the current event/revision; on timeout, replacement, role mismatch,
   invalid pixels or changed owner refuse.
5. Pass only validated structured bytes to the existing left-media slot;
   preserve plain message display and separate avatar/icon. Do not advertise
   body-images until the supported native acquisition and broader sender
   semantics are proven. No generic markup execution or network fetching.

The test `tests/notifications/test_browser_media_receipt_feasibility.py`
uses a private synthetic D-Bus interface (not the notification service) to
qualify real sender PID/UID receipt versus a second process, exact same-event
resource custody, no-follow file acquisition, and bounded PNG validation.
It deliberately has no callable production integration or arbitrary path
input. It cannot establish that ordinary Brave currently exports an
authenticated receipt or that this proof is deployed. That work remains
in the browser/native notification bridge.
