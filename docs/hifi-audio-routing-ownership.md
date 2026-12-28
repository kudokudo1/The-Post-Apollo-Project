# Hi-Fi / Apollo Mixer // Audio routing and ownership

Working reference, updated December 27, 2026 for native PX-6 insert and track conditioning candidates. Source and disposable native-test coverage are distinct from acceptance on the operator's current desktop. This is the map for learning and development, not a new audio route, DSP preset, or authorization to open a microphone.

## 1. Follow the signal, not just the controls

A useful way to understand a channel is **source → input gain → processing → channel fader/mute → selected mix or send → output**. Each stage changes a different part of the signal's lifetime.

- A source produces audio; an input gain changes level entering processing. A PipeWire input-volume control may be software gain, not a hardware microphone preamp.
- A fader changes a channel's contribution to a mix. A meter observes a signal; it does not amplify it. A system-output volume is not an independent channel send.
- EQ is frequency-selective gain. Compression, pan, filters and FX are separate operations. CUE is a monitoring mix; AUX is a separate send which may be pre- or post-fader. A saved output assignment is not yet a live bus.
- Transport (play, pause, seek), digital media/file custody, and audio signal routes have separate owners. A connector's shape, stored preset, visible plug, or selected player does not prove an active signal.

Use the [official Teenage Engineering TX–6 guide](https://teenage.engineering/guides/tx-6) and [input-channel signal-flow diagram](https://teenage.engineering/_img/6346db43ea5f4d74cad84372_original.pdf#page=85) to research these relationships. TX–6 is a reference for six stereo channels, configurable knobs, EQ, cue, aux and other processing; PX-6 is a Post Apollo instrument using our existing software owners. Do not copy the reference settings, claim its hardware features, or assign the three PX-6 knobs before design decisions.

## 2. PX-6 channel identities

| Strip | Without an explicit PX-6 mix session | With a verified PX-6 speaker session |
| --- | --- | --- |
| **REC** | PX-7 saved-take playback gain/mute via the recorder's own AudioOutput. The strip is not the microphone. | Independent REC return; the exact PX-7 take route or explicitly enabled Live microphone feed can enter it. |
| **LIB** | Dedicated local music MPD owner gain; exact playback peer/serial verification. | Independent Library return, only for audio specifically assigned to it. |
| **RAD** | Dedicated Hi-Fi Radio owner gain and stream, separate from Library. | Independent Radio return. |
| **WX** | Weather Radio's own gain ticket, exact playback peer and station owner. | Independent Weather return, not another radio instance. |
| **EMP** | Empress's explicitly selected playback stream's gain/mute; MPRIS player control is a separate selection. | Independent Empress return; a selected control target alone does not send audio into it. |
| **SYS** | Current default desktop audio sink's volume/mute. Does not change the selected output. | Independent system mix input, only for sources expressly routed into it. It is not a copy of the default output monitor. |

The channel owner is `MediaDeckPx6Channels.qml`. The explicit speaker session is `scripts/audio/px6_speaker_session.py`, observed through `MediaDeckPx6PrivateSpeakerMix.qml`. It uses a selected physical output, separate exact strip returns, and refuses to substitute the desktop default when that output disappears. It is not automatically started by opening the widget. See [actual session usage and connector contracts](../scripts/audio/MEDIA-DECK-PATCHBAY.md).

The radio owner in `services/media/WeatherRadioOwner.qml` exposes the exact station/transport and gain tickets to PX0 and WX. Weather Radio remains independent of Hi-Fi Radio, MPD Library and Empress. A widget can display/control the existing owner without creating another player.

## 3. Current controls and boundaries

| Area | Current behavior | Not yet delivered |
| --- | --- | --- |
| **Apollo Mixer** | `ApolloMixerVolumePane.qml` observes PipeWire app playback nodes, the default output, and a verified physical default input. Real volume/mute, exact app source pin/hide inventory and explicit default-output selection. | Input preamp/DSP hardware control, independent live output buses just because A slots appear. |
| **A1–A32** | `ApolloMixerHardwareOutputs.qml` keeps three initial and up to 32 stable numbered, optional hardware assignments. | Assignment alone does not make a mix or link audio; the [disposable auxiliary bus witness](apollo-mixer-aux-bus-native.md) is an architectural proof, not a production bus owner. |
| **PX-6 CUE** | `MediaDeckCueRoute.qml` and `px6_cue_client.py` allow an explicit physical CUE OUT → MONITOR IN drop to a selected verified output, with selected main/tracks and level. Fresh drop is required; changed settings, unplug or lost output stops the old lease. | Merely opening the menu or restoring a cable does not activate the route. |
| **PX-6 AUX** | `MediaDeckPx6RouteDraft.qml` records session settings for send level and pre/post-fader selection. | A general live AUX output owner or a production send mix; the separate verified Hi-Fi Library speaker AUX/PATCH IN path is not this draft menu. |
| **PX-6 PATCH IN** | One exact physical TRS source; stereo, one-tip mono, or centered SPLIT with independent tip/ring weighting. Confirmed split balance uses the same strip and existing fader. | No second independently assignable strip is invented. A mono cord caps the effective input mode to mono. |
| **PX-6 MAIN** | Canonical owned MAIN monitor has normalized master gain readback, independent of the system default. The home selector controls this only with exact current owner. | No host-wide output or default-device gain authority. |
| **PX-6 FX I** | One optional actual shared stereo room send/return owned by the explicit speaker session. Per-strip post-fader sends, return and preset readback; no new worker when idle. | No claim of proprietary hardware algorithm or generic AUX bus. |
| **PX-6 FX II** | A newly explicitly started native session owns one shared rack with actual low/high-pass filter, stereo tremolo and bounded hard-clip distortion on one selected track or MAIN. Bypass restores exact dry; confirmed readback only. | Crusher and Freeze stay visibly dry previews; compressor and other per-track DSP are not wired. Existing already-open sessions need explicit restart to acquire the rack. |
| **PX-6 EQ / track processing** | Existing HIGH/MID/LOW dials and track pages consume exact owner readback in a newly started native session: ±18 dB software trim, signed HP/LP, 100 Hz/1 kHz/8 kHz EQ and stereo balance. Independent of the FX I/II bank and existing fader; raw CUE stays raw. | No physical hardware preamp or general compressor/bitcrusher/Freeze algorithm. Old/no-rack sessions remain truthful dry previews; no automatic promotion of draft values. |
| **PX-7** | `MediaDeckTakeCapture.qml` and `hifi_record_take.py` record from a permitted input, exact Hi-Fi stream, or verified patch-in. The current shared PCM capture is 16-bit/48 kHz stereo, optionally encoded into supported media profiles. `MediaDeckRecorderTransport.qml` owns take playback, gain and output choice. | A real multitrack mixer, general microphone processing or guaranteed high-resolution acquisition. See [media format scope](hifi-media-formats-roadmap.md). |
| **PX-5** | A seated SAVE card provides read-only scoped access to validated radio/library favorite references and docked layout metadata through `MediaDeckW.qml`'s exact card lease. | No generic filesystem mount, audio file transfer, recording-device ownership, or permission for other widgets. Eject invalidates the grant. |

Physical microphones, detachable speakers, and cords can exist as visual gear without a physical hardware node or accepted audio route. The widget patch bay is not itself a device authorization. The PX-7 microphone setting affects its local audio capture/feed, not the default recording device or other apps.

## 4. Resource and microphone lifecycle

- **Status is not capture.** PX-6's microphone status reads a verified physical default source's readiness/mute without recording it. Apollo Mixer currently opens a transient exact-serial microphone peak meter while monitoring is visible and its verified source is unmuted (`apollo_mixer_mic_peak.py`). It samples to emit numbers, does not save audio, and ends on loss/closure. This is real temporary mic capture, not merely inventory.
- **Live is explicit.** Use PX-7 Live → Choose Mic → Enable Feed only with the active PX-6 session and its REC strip muted initially. This is a dedicated one-way feed, not a recording file or system capture device; close/leave/disable or lost source/session stops it. Saved-take and memo recording remain separate owners.
- **Playback metering is bounded.** Visible, verified source meters observe exact serials and expire stale samples; monitor workers should not stay alive for invisible, unavailable or unselected sources. A persistent playback owner may keep playing while a browser or widget face is hidden; a visual layer and a live route have different lifetimes.
- **Revoke on real loss.** Exact source/session/route loss and unplug withdraw the affected owned links. No automatic default-output fallback, neighbor capture, recreation by restored layout, or duplicate monitor feed. Do not silently retarget a saved device identity to a replacement.

## 5. Next slices, in dependency order

1. Add a unified, read-only diagnostic view: exact route/source owner, verified output/device, idle/live/selected/stale distinctions, and per-meter/worker lifecycle; measure before changing behavior.
2. Expose the existing explicit PX-6 session start/stop and selected speaker controls through the instrument, with verified readiness and termination; do not launch or change default on open.
3. Implement actual Apollo A-bus ownership from the proven independent private send/monitor model: one explicit routing session, exact input/output identities, isolated per-send gain, independent monitor scope, deterministic revoke. Keep A assignments distinct from live links.
4. Complete AUX output selection and send behavior while preserving the existing CUE lease. Decide how pre/post sends should behave through fader and bypass before wiring them.
5. Qualify real compressor, bitcrusher and Freeze algorithms before granting audio authority; gain, pan/balance, HP/LP and EQ now have the native track seam. Optimize processing resource lifetime before expanding more modes. Reuse the exact owner for a future compact mic-conditioning instrument. Do not assume the current visual knobs equal a specific processor.
6. Qualify the selected microphone/output cases, mute/unplug/close/stop, independent streams, route loss, no fallback, and resource retirement using disposable nonmusical fixtures first; operator listening/visual acceptance is a separate checkpoint.

**Existing verification pointers:** `tests/media/run_px6_mix_io_private.sh`, `tests/media/run_px6_cue_private.sh`, `tests/media/run_px7_live_feed_private.sh`, `tests/media/run_weather_radio_owned_native.sh`, `tests/run_apollo_mixer_aux_bus_native.sh`. Do not confuse a private test's support with a live session or create a route solely to verify its presentation.

### PX-9 playback cue markers (distinct from PX-6 CUE routing)

Three physical PX-9 cue keys remember playback positions for the exact medium
in the current deck session. Middle-click records an observed position; left
click seeks to that marker only under a fresh, currently valid playback
lease. An ejected disc becomes cold and cannot seek. Re-seating the same
exact medium recalls its three positions without starting playback; a
different or changed file has a separate marker set. A stopped cue remains
visible but cannot seek until the operator explicitly presses Play.

DVD and private PX-7/Shelf audio use the existing local-file URI and five-field
fingerprint (not title or file name). A written PX-9 private receipt can use
the same exact lease identity. Indexed library discs without a full durable
file receipt are restricted to their existing live route/owner epoch/queue
identity; a newly created queue is not assumed to be that old disc. The
position bank is bounded to 256 exact media without silently evicting an
existing marker. It stores positions only, not an audio stream, output access,
or permission to seek. No files are created, edited or moved by cue memory.

This qualification is **session retention**, not cross-restart archive storage.
PX-7's existing take-label store is scoped to its recorder inventory; PX-5
card storage owns separate settings; neither is a generic PX-9 cue store.
A durable exact-file cue index or shared media metadata owner, and stronger
indexed-catalog lineage, require a separate storage design decision.
