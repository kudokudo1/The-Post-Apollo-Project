# Hi-Fi browser-audio isolation bench (operator protocol)

**Status:** experiment, not certified tab-level targeting.  
**Owner:** Media Deck. This does **not** touch AppControlW, shell wiring, or Team 6's extracted service.

## Setup

1. Pull `main` and restart Quickshell. Play a normal YouTube video in any existing MPRIS-compatible browser. No downloaded music is needed. The Hi-Fi opens from its taskbar button.
2. In the display, choose **USE MPRIS**. If more than one external player is exposed, open **CHOOSE PLAYER** beside the volume slider and select the intended one. The seven transport keys now act on that one MPRIS player; **LOCAL / MPD** restores the previous MPD-only controls. Browser MPRIS may represent the browser's current media session, not the individual YouTube tab.
3. Verify that the displayed title changes to the currently playing media and that play/pause works. If it does not, stop here: the transport bridge itself is unverified.
4. Open a **second tab in the same browser** playing its own audible content. Both audio sources must actually be sounding simultaneously for the comparison to mean anything.
5. Read the **AUDIO: N APP-MATCHED STREAM(S)** line in the Hi-Fi. It uses the extracted `services/audio/ApplicationAudioService.qml` `resolve()` and `pactl` observations. A candidate stream is only an *application match*: it does not prove a tab-specific route.

## Browser/tab identity evidence snapshot

The repository now has an optional, read-only operator probe:

```bash
python3 scripts/media/browser_audio_evidence.py
```

Run from the repository root with both Brave tabs playing. The probe reports
MPRIS player/title observations, PipeWire sink-input index and app/media
metadata, and **only existing** Chromium/Brave DevTools `/json/list` tab
observations when the running browser already advertises a debugging port.
It does not enable remote debugging, inspect page contents, connect to a
DevTools WebSocket, open/close a tab, or change audio. If no endpoint exists,
it says so; the current session should **not** be restarted just to force it.

The output intentionally drops tab URLs (retaining only their hostname) and
DevTools WebSocket URLs. **Review titles for private information before sharing**.
AT-SPI tabs are not queried by the probe; those belong to Team 5's extracted
`TabSurfaceProvider`, which is not yet a mainline Hi-Fi dependency.

The probe's pure tests can be run without any active audio or browser:

```bash
python3 -m unittest discover -s tests/media -p 'test_browser_audio_evidence.py'
```

Recording an observable title in both outputs is **not** itself proof of
tab→stream ownership. The identity and safety handoff is documented in
`MODEL/contracts/media-tab-audio-identity-v0.md`. No automatic stream-to-tab
mutation is authorized by this probe.

## Empress audio: exact, explicit stream control

Choose the external player with **USE MPRIS** / **CHOOSE PLAYER**. Then use
**CHOOSE STREAM** to pick the exact live playback stream. **MUTE** toggles
that stream's mute state and **VOLUME** focuses its horizontal fader. The
controls remain disabled until there is an exact choice; selection alone
does not change sound or start playback.

Each write re-reads the MPRIS bus owner and checks the same player/track,
PipeWire graph lifetime, node object, serial and audio object. Changing
players or tracks, replacing a stream, or restarting PipeWire clears the
choice. A release after cancellation cannot change a replacement node.

**This is stream-level control, not tab-level control.** A manually chosen
browser stream may contain multiple tabs. No stream is chosen automatically
from a display name, title, PID claim, nearby stream or loudness. MPRIS
transport and its Volume property are not used as a substitute for exact
PipeWire gain. Automatic association needs a trustworthy player/session to
actual stream identity provider. The old three-second probe is no longer
wired to the deck.
