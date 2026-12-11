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
