# Hologram H3a // Native read-only palette subscription pilot

**Status:** native Qt rehearsal; depends on the H2b profile owner at
`6ff5522b1909070af1166cf56cd2952651b511a8` (#5485).
No installed widget, production path, global palette migration or app reload.
This is the first native seam, not full Hologram visual application.

## Call boundary

`services/hologram/PaletteSubscriptionCandidate.qml` exposes a small
transport-neutral, editor-independent QtObject:

| Method / state | Purpose |
| --- | --- |
| `requestSelected()` | Begin explicitly correlated readback; emit `resolveRequested(requestId)` |
| `receiveSelected(requestId, raw)` | Trusted read-only owner transport supplies the actual H2b resolve reply; validate relationship and supported shapes |
| `fail(requestId)` | Reject current failed transport request; leave prior resolved selection intact |
| `color(name)` | Reactive selected color; existing Colors singleton fallback for missing/unselected supported roles |
| `previewDraft(document)`, `previewColor(name)`, `clearPreview()` | Independent pure draft preview, never selected or published |
| `status`, `appearanceRef`, `colorRef`, `selectedPalette`, `pendingRequest` | Observable selected readback and status; no writer |

A UI caller can use H2b's explicit preview, publish, select and rollback
operations, wait for the owner's acknowledgment, then ask this subscription
for a readback. It never sends write commands, sets filesystem paths, calls
external applications, or makes storage selection mean that every consumer
has changed. A new request invalidates late replies from prior requests.
The subscription checks response shape and matching typed appearance/color
identity, reference and schema. H2b's fixed local owner has already validated
the exact package bytes and SHA-256; this subscription is not a substitute for
that authority or an arbitrary untrusted JSON importer. The fixture transports
only `{"operation":"resolve"}` using real asynchronous native Qt QProcess
with a finite timeout and fixed candidate script. The eventual mounted
Quickshell process bridge requires its own ownership/admission review.

Cold startup uses unchanged `components/Colors.qml` values until an exact
selected reply. The existing v1 palette has no rose: the native presentation
uses the existing default for that unsupported role without changing or
upgrading the stored v1 record. An invalid/missing/corrupt owner reply becomes
`ORIGINAL_FALLBACK` if nothing was accepted, otherwise
`LAST_KNOWN_GOOD`; no silent reset or speculative retry. Preview is a
separate value and only opt-in preview consumers see it. None of these
statuses assert full native application across all components.

## Native proof

`tests/hologram/palette_subscription_native_harness.qml` mounts actual
`SurfaceFrame` and `ActionButton` existing components. Both opt into one
subscription for their established cyan ink. A third unsubscribed SurfaceFrame
retains the original color. ActionButton's existing interaction, selected,
pressed, keyboard and destructive rules are unchanged; its idle border/ink
use the subscribed value, not a competing state machine.

`test_palette_subscription_native_qt.py` creates real disposable H2b
profiles, publishes two independent appearance references, selects the first,
selects the second, rolls back and restores Original through the owner.
The native QProcess bridge resolves each actual selection into QML. Real
rendered pixel samples demonstrate the two consumers change from #55CFCA to
#E4A913 to #26B74F. Original readback and restored screenshots exactly match
the cold fallback pixel-for-pixel. Storage selection before explicit readback
does not mutate the fixture; preview stays independent; the actual button
click/selected state survives a palette switch. The test delays a real
response, sends mismatched typed content as fault injection, corrupts the
disposable state to exercise warm and cold fallback, and closes the fixture.
No real user theme/config/files or application sessions are accessed.

```sh
python3 -m pip install 'PySide6==6.10.1'
python3 -B tests/hologram/test_palette_subscription_native_qt.py
```

Optional `HOLOGRAM_NATIVE_CAPTURE_DIR` saves four real offscreen Qt
screenshots; the hosted workflow stores those artifacts. The test invokes
native Qt, not the user's Quickshell compositor, and does not qualify the
GPU render backend, global Colors reactivity, other editor paths, materials,
sound, widget/module/setup profiles or foreign application adapters.
Those remain distinct milestones. Normal Post Apollo imports and Colors
defaults remain untouched.
