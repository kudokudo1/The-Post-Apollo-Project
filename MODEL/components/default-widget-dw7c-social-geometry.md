# DW7c // External Social header geometry contract (fixture only)

Status: proposed, no production activation. DW7b #3600 merged 21/21. This is a cross-owner handoff, not a complete widget migration.

## Evidence

- Post Apollo baseline cc8dd145361774b2ec6454728453ac95da2611c7: MessagingW.qml owns the 110px rail, external input mask, and forward/inverse host geometry. DiscordGeometry.py owns the helper handshake; DesktopWindowBridge.py is a separate explicit desktop docking owner.
- SwayPX master af7270feadc51079077fc9b1de4a27ceb075e112: sway/stage_director_social_native.c exact pair validates the side rail (40–500px), symmetric inset (0–20px), guest y = host y + inset, and guest height = host height - 2*inset. Current command is stage_director_social pair HOST GUEST RAIL INSET. It cannot encode an asymmetric top reservation. Link: https://github.com/kudokudo1/Post-Apollo-SwayPx/blob/af7270feadc51079077fc9b1de4a27ceb075e112/sway/stage_director_social_native.c
- Native pairing and legacy helper must agree. A 56px QML-only change would leave the external window over the header or cause the inverse follower to move the host incorrectly. No use of symmetric inset as a substitute.

## Proposed geometry (not implemented in SwayPX)

For host H=(x,y,w,h), rail R, symmetric perimeter I, header T=56:
guest=(x+R+I,y+T+I,w-R-2I,h-T-2I).
Inverse adds the exact reservations back, subtracts them from the guest origin. Coordinates can be negative on other outputs. Host input is the union of the top band and rail below it; neither intersects the guest rectangle. Minimum host width R+260 and height max(260,T+2I+200) are candidate conservative constraints inherited from native-pair bounds. Reject unsupported/inexact geometry rather than silently clamp. Native size limits and fractional-output behavior still need real compositor evidence.

## Handoff / activation gates

1. SwayPX owner: design explicit versioned asymmetric pair capability, exact identity and lifetime, guest-leader and host-leader moves/resizes, output changes, geometry acknowledgement and clear/revoke. Preserve v1 command and old behavior. No authority from an app name or user selection.
2. Social owner: jointly update Python helper forward/inverse, QML forward/inverse, separate DesktopWindowBridge placement and input region; ensure both native and fallback geometry agree. Never enable the new band based merely on successful process launch. On unknown/rejected capability keep the current v1 layout and input mask.
3. Real native fixture: actual isolated Wayland host/guest and input routing (header, rail, guest), actor replacement, unmap, switching provider/companion, focus, move, resize, minimum sizes, multiple outputs, close/reopen and downgrade to v1. Verify PHONE stage and Settings independently. No actual provider login or publication required.
4. Only then activate the external header in production, after coordinated review and native acceptance.

## Verification

Existing native-handoff workflow executes added Python fixture tests. They validate proposed geometry and demonstrate the actual current bridge refuses the proposed placement without issuing a pair command, while the original placement still admits. Mock IPC is not compositor verification. No QML, helper, desktop bridge or SwayPX production changes in this PR. No new authority or processes. No live Hospital registration verified in this session.

## DW7c.1 / DW7c.2 — native capability merged; bridge candidate

SwayPX #230 merged at 6feb5bd5aad0c4e795ccff4d78a6d348aa6e0706; final head bf7dd16b, run 48941535003, all 5 workflows green including actual native V1 and V2 actor journeys. Post Apollo baseline 9954cb1f169dd2798ff4046a66644cc079101552. DW7c.2 adds exact integral 56px forward/inverse projection (negative output origins accepted, invalid or insufficient boxes rejected) and a construction-only Bridge candidate that probes supports header-v2, then pair_v2 only for already aligned visible/docked exact XDG members. V1 default key/commands/follower unchanged. V2 capability denial, pair denial or status loss never falls through to V1 follower; status probe/backoff retained. No new stdin command or CLI option; run() explicitly refuses candidate until owner-coordinated activation. Tests exercise 54 projection combinations against the independent fixture, invalid rectangles, version/probe denial, native loss and identity replacement with mock IPC. No QML, DesktopWindowBridge, installed compositor or provider changes. Full owner transaction still required for capability discovery before redock, geometry ACK, identity-specific status/revoke across compositor replacement, input mask and fallback rollback. Mock IPC is not native Messaging acceptance. Next DW7c.3 coordinated QML/bridge candidate and separate desktop owner, keeping external production gate off. No live Hospital registration verified.
