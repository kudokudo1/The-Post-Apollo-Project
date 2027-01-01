# Time Machine // full private managed session acceptance

Evidence-only optional native fixtures. No production activation, new
launcher default, browser extension, or profile/tool mutation.

The exact Company-compatible SwayPX review candidate tested has SHA256
52088c60bcc07340855b9e51be9de1525546aeae55dbab81276d7f5b0eed7e64;
it includes #254 690178229bce43d8b51278c13e86ded981fe4cba and #255
5b2d4cf2830c1578b59bf88e2702a5cdba0b9419. Core 01c18ef5c424bd78909190d846cac145eb281d12
contains TimeW #6421, Power #6422, exact Kitty Mark #6417 and prior
Kitty pre-exit #6411. Pretty Kitty #4 combined owner source is
a37bcb0f56084c1a4a1dd25746d293e2822b28ab. Real installed pinned Brave
1.94.121 / Chromium 152 and staged Kitty 0.51.1 were used. Previous
component qualification is not replaced.

## Native integration witness

The two actual native Brave windows and an actual managed Kitty OS
window containing two tabs were private synthetic instances.
Time Machine full Save verified the actual opaque native window
receipts and acquired the exact immutable Kitty Mark. The fixture
opened one more Kitty OS window after that Mark. It then invoked the
actual ordered Power helper (no power command): latest Kitty three
windows saved, exact Brave child completed native rc0, private
compositor remained alive. A cold private compositor restored the
exact same two Brave opaque receipts, TimeW moved both to their
original exact rectangles, and its actual installed-desktop-ID
launch opened the selected older Kitty Mark (two tabs, not newer
three). The original Kitty OS window was tiled, so its geometry
was not claimed. Actual result:

    partial; moved 2, opened 1, in_place 0, pending 0, skipped 0
    floating verified 2, unavailable 0

The separate parameterized rerun with --float-kitty also passed actual
cold unique Kitty floating placement. All three exact rectangles were
verified (two Brave plus one Kitty), the selected immutable two-tab
Mark opened, and ordinary result was:

    complete; moved 2, opened 1, in_place 0, pending 0, skipped 0
    floating verified 3, unavailable 0; tiled unsupported/uncertain 0

Actual managed Kitty native layout is independent
from ordinary TimeW window placement; no arbitrary foreground command
replay or terminal scrollback guarantee.

## Native Brave four-tab and Cancel witness

A separate actual native fixture created two windows with two distinct
loopback test pages each (A1/A2, B1/B2), different active tabs (A2 and
B1). A disposable private test extension used the actual browser tabs
API to create the fixture once and report actual window membership,
tab index and active state. On cold restore it was observation-only:
no recreation, production extension requirement, user profile access,
or session reconstruction.

Pre-dispatch cancel refused before SIGTERM; the exact real browser
and its two mapped native opaque receipts stayed alive. Post-dispatch
cancel occurred after actual browser child rc0 while the *test only*
held the response: actual Power helper returned canceled rc23,
private compositor stayed alive, no Power action and no second
signal/auto retry. The explicit cold browser relaunch restored the
same two actual opaque native receipts, all four tabs, exact
per-window membership/order and both active tabs.

## Explicit native rerun

These require supplied reviewed artifacts, not an installed or active
desktop session. Both create their own private headless Sway runtime,
HOME, browser profile and loopback fixture. Never invoke them against
a live session. Use the same pinned binaries/owner source and exact
reviewed Sway hash:

    python3 -B tests/timew/test_machine_managed_session_native.py --private-native \
      --sway /review/sway --sway-sha256 REVIEWED_SHA256 \
      --sway-lib /review/lib --brave /installed/canonical/brave \
      --kitty /review/kitty/bin/kitty --kitty-owner /review/pretty-kitty \
      --zellij /installed/zellij --render-device /dev/dri/renderD128

    python3 -B tests/timew/test_machine_native_brave_tabs_cancel.py --private-native \
      --sway /review/sway --sway-sha256 REVIEWED_SHA256 \
      --sway-lib /review/lib --brave /installed/canonical/brave \
      --render-device /dev/dri/renderD128

The Kitty owner scripts are checked against exact #4 SHA256s. Both
fixtures require deliberate command-line selection and are not added
to broad automatic CI requiring local artifacts. They complement the
existing hosted pinned SwayPX/TimeW cold geometry fixture, which remains
independent. The Company CRT deployment/reattach decision remains
separate; this is TimeW evidence, never a live install authorization.
