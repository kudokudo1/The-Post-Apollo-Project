# Media Deck socket and cable identity

- The bottom Hi-Fi jack is Deck Out. Its normal output picker stays
  independent from the Receiver's source display.
- The Receiver has seven exterior rings total. The top four remain stereo
  inputs with the existing IDs receiver:in-1 through receiver:in-4.
  The private PX-7 trial cannot use positions 5–7 as destinations.
- The bottom three rings hold the exterior sends for separate visual
  patches. Their initial associations are `receiver:send-1` → LIB,
  `receiver:send-2` → RAD, and `receiver:send-3` → EMP. The full runs remain
  visible while both panels are open. Otherwise, the visible end tucks under
  the deck. Any of the three send plugs can be pulled and reseated without
  changing the patch. Mode changes never fade or move the runs. EMP indicates
  a control relationship, not an audio send.
- No audio is started, copied, or moved by this UI. The hardware-free pilot
  and explicitly enabled PX-7 receiver trial are separate.

## Configurable sockets later

Keep permanent physical IDs separate from assigned source and role. Extend
the catalogue with saved, validated assignments rather than deriving a
socket's function from its position, label, or the deck's current mode.
Validate the signal type, allowed directions, duplicate occupancy, and
self/feedback loops before applying a patch. Preserve the prior assignment
if the selected endpoint is missing; never fall back to the desktop output.
Change visibility independently of assignments.

## Sidecar speaker direction

- The fixed PX-7 front grille opens Record Source. The detachable PX-7
  speaker opens the existing saved-take output picker; it never opens the mic.
- The desired PX-6 speaker signal is a dedicated fader mix, not a copy of a
  physical output. SYS belongs in that mix as an independently mutable channel.
  When the mix is enabled, SYS should contain desktop playback not already
  assigned to another strip; don't tap the default sink monitor, which could
  count those streams twice or feed the mixer output back into itself.
- With no mix session, SYS still adjusts the ordinary desktop sink. With a
  session running, the faders bind to six separate mixer returns; SYS only
  contains sources explicitly sent to its input. No master-output monitor is
  brought in, so other strips do not enter SYS accidentally.

## Explicit PX-6 speaker session

Use the session helper as a normal desktop user. It never starts automatically
and never sets the desktop default. Open the PX-6 sidecar for the faders.

1. Run python3 scripts/audio/px6_speaker_session.py --list to see the eligible
   hardware outputs and their current PipeWire serials.
2. Run python3 scripts/audio/px6_speaker_session.py --enable --output-serial
   SERIAL, using the actual listed serial. Leave the command running while
   using the mixer. The sole stereo monitor is pinned to that device.
3. In a player's output picker or the desktop per-app audio router choose one
   input, such as PX-6 LIB for Library or PX-6 SYS for an app you want on SYS.
   Assign only one strip per source. App audio not assigned to PX-6 remains
   separate. Optional --source STRIP:SERIAL pins are for exact stereo streams
   that are not already playing somewhere else.
4. Ctrl+C stops the session, withdraws the fader binding and removes its
   endpoints. If you selected a PX-6 input in another app, reselect that app's
   usual output after stopping. That app's own fallback policy still applies.

The isolated audio check covers an explicit stereo source, measured speaker
signal, strip mute, no signal at the default output, and removal of the
selected output without reusing the default as the mixer destination.

## PX-7 Live → PX-6 REC

1. Run the current PX-6 speaker mix with the explicitly selected output.
2. In PX-6, mute **REC** first. Live does not change fader, mute, or desktop
   default settings. Use headphones if deliberately monitoring the mic.
3. Open PX-7 **Live**, use **Choose Mic** to select the physical mic, then
   press **Enable Feed**. The mode switch and device browser do not open
   the microphone on their own. The screen shows **LIVE FEED / PX-6 REC**
   only once both ends are verified.
4. Press **Disable Feed**, leave Live, close PX-7, or close Hi-Fi to stop.
   Opening an alternate PX-7 view or starting a saved take also stops the
   feed. It stops rather than reconnecting if the chosen mic, PX-6 mix, or
   its selected device changes or disconnects.

This is a one-way route into the REC strip, not a desktop monitor or a
virtual capture device for Camera or OBS. Saved Takes and Memo still use
their independent recorder path. No microphone device is saved as a
fallback. A PX-6 session already open on an older version must be restarted
by the operator before its REC identity can be used.

## Empress stream output

In Hi-Fi, open Empress, select the player, then explicitly choose its current
playback stream. Reopen **Choose Stream → Output Device** (or right-click the
selected stream key). Pick a target and press **Move Selected Stream**.
This is an app stream, not a tab, the Hi-Fi Library/Radio output, or the
computer’s default. It does not mirror a stream into PX-6.

The picker accepts local PipeWire-backed Pulse playback and hardware output
devices with unique serial identities and one observed current route.
Only an explicitly chosen move can change the current stream. WirePlumber may
remember that destination for the same verified app if its existing policy
allows it; the picker never changes the policy or the desktop default.
Generic or ambiguous app restore identities are refused rather than affecting
other apps. A changed stream, original target, or device does not trigger a
retry or fallback.

### Playback Controls versus Audio Apps

**Choose Player** keeps the MPRIS playback-player list separate from **Audio
Apps**. An Audio Apps entry is one exact active playback stream, even when
two have the same app name. Picking one grants volume, mute, and eligible
output-device control; it clears the old transport target. Play, pause, and
skip still require an explicitly chosen transport player. Changing or
losing the audio node drops the audio-only selection rather than guessing
which replacement stream belongs to it.

## PX-7 saved take → PX-6 REC → assigned speaker

With the explicit PX-6 speaker session running, open PX-7 and PX-6.
Pull and reseat either end of the cable between PX-7's saved-take output
and the PX-6 REC jack. Both cable ends and the PX-6 speaker module must
be seated. The physical drop verifies the REC input, its mixer strip and
the session's selected speaker; it never starts playback. Select a saved
take and press Play. REC gain and mute affect that playback through the
mix, not other strips or the desktop output.

Picking up a connected end interrupts that route. Parking a plug,
removing the speaker, or losing the verified session blocks playback
rather than using System Default. Choose an ordinary output explicitly
to leave patch mode. Ports other than the existing PX-7/REC pair do not
gain audio routes from visual fitting. Speaker selection still uses the
explicit mixer session helper above; merely moving a speaker never
changes the desktop default.

### Hi-Fi Library Deck Out (explicit, provisioned Receiver inputs)

This is a separate Library start mode. Choose a Music folder, leave the managed
Library unstarted, open Hi-Fi's **Output** picker, and select **Start Library
in Deck Out Mode**. This starts the independent Library without playing it.
The ordinary output choices still work as before. An existing Library owner,
even an idle one, is not restarted or retargeted. The equivalent explicit
managed-owner action is `hifi_persistent_player.py ensure library --deck-out
--folder <chosen-library>`.

Pull the free end of the Hi-Fi bottom cord into a **provisioned Receiver input
1–4**. The route is admitted only for the managed Library in this mode.
Receiver inputs are exact stereo PipeWire virtual sinks named
`post_apollo_receiver_in_1` through `post_apollo_receiver_in_4` per the socket
catalogue. The patch does not create them, route their output onward, or turn
them into default devices. A visual seat on an unprovisioned or occupied input
does not imply active audio. The Receiver displays verification and errors.
It can wait for playback on a confirmed empty input without starting any track.

Only the dedicated MPD child's exact left/right playback ports can feed the
socket. The silent Deck Out sink is not recorded or forwarded; an unrelated
stream on it is not mixed in. Pulling either end removes the borrowed stereo
edges and does not stop MPD, alter the song/queue, or fall back to speakers.
Switching the screen mode keeps the Library connection; it never starts
sending Radio or Empress instead. Hiding Hi-Fi keeps an already verified cable
connected while the shell and exact Library owner remain alive; hiding before
verification cancels the unconfirmed attempt. Reopening never creates or
re-arms a route. A real unplug, peer or socket loss, shell exit, or
route failure revokes the route, so a fresh seating is then required. The existing Library owner remains
running until explicitly stopped by the operator, so switching back to a
hardware-started Library requires ending that dedicated owner first; there is
no automatic restart or migration. Nothing here changes Radio, Weather, Empress,
or desktop output policy.

Disposable native audio witness (no hardware or host audio services):
`bash tests/media/run_socket_defined_audio_patch.sh --library-deck-out`.

### App Control OUT to Receiver EMP IN

This cable sends the selected app through Receiver EMP IN to the PX-6 EMP strip. Provision a stereo virtual
PipeWire sink with the exact name `post_apollo_receiver_emp_in` first. In
Empress, explicitly choose the app's playback stream. Start the foreground
PX-6 speaker session with its own exact selected output, as above. The EMP
strip’s own fader and mute control only this playback in the mix. With both widgets open,
pull either of the cable's original plugs out, then return it to its own socket.
Painting the cable or opening a widget never enables audio. The app stream
must be exact stereo and genuinely unassigned; this does not move or mirror an
existing audio route, choose a speaker, change the desktop default, or touch
the separate EMP control line or SYS. Other cables fitted to these mouths
cannot turn on this route.

A verified cable stays connected while either widget is tucked away, as long
as the shell and the same selected source and Receiver input are still alive.
Unplugging, replacing the selection, disappearing endpoints, or shell exit
releases the self-owned links. Reopening does not re-arm the route. Loss of the verified PX-6 speaker or
session removes the entire owned route rather than using a fallback.
Private native graph witness: `bash tests/media/run_socket_defined_audio_patch.sh --receiver-emp-speaker`.

### Private EMP stereo/mono witness (not wired to a live gesture)

Run `bash tests/media/run_socket_defined_audio_patch.sh --receiver-emp-channel-mode`
to measure the channel-mode processor on the same isolated graph. Stereo
keeps channels intact; mono averages each pair with a half-weight per input
and sends the same result to both sides of the explicit stereo output. The
processor reads and writes the same signed 16-bit format and frame count.
The private fixture cuts the owned downstream playback before unplugging so
buffered samples aren't drained into a speaker. This fixture does not change
or hot-switch the production link. Production attach would need an owned
processor lease with the same teardown on the real unplug, mode change or
endpoint loss, verified before exposing the route to the control.

The witness also exercises a break-before-make mode flip under the same
upstream lease and a private watchdog that retires the exact downstream
process before releasing the app when the source or explicitly selected
speaker disappears. It checks closed-route silence after the cut, not a
sample-level silence guarantee between loss and watchdog detection. An
unrelated output remains silent and the replaced playback source does not
reconnect without a new explicit lease.


### Hi-Fi Library → Receiver SEND 1 → PX-6 LIB

This is separate from ordinary Library playback and receiver-only Deck Out.
With the PX-6 speaker mix already running at an explicitly selected output,
choose **Start Library in PX-6 Patch Mode** in the idle Library's Output
picker. Leave **Receiver SEND 1 → PX-6 LIB** seated, then connect the
Hi-Fi bottom tail to a provisioned Receiver input 1–4. The cable does not
start a track; use Play separately. An existing dedicated Library owner is
not restarted or retargeted.

The owned lease spans both stereo legs and the exact selected speaker. Pull
either lead, or remove the selected speaker, and the route revokes without
changing playback state, the queue or the desktop default. A replacement
device or reopened deck never silently re-arms it. A verified connection can
stay in place when the deck folds away. The receiver-only choice still stops
at its Receiver input and does not borrow this speaker route.

### PX-6 FX I // owned stereo room send and return

FX I is an optional child of the existing explicitly selected PX-6 speaker
session, never a default sink or new player. A new owner starts OFF, all seven
post-fader strip sends at zero, and a normalized wet return preset at 50%.
The room defaults to MEDIUM. It creates no filter graph until explicitly enabled
and at least one send and the return are nonzero. Bypass, zero return, all sends
zero, loss of any exact source/return/control receipt, or session exit retire
only the wet graph. Opening or closing a display is not an audio mutation.

One native PipeWire filter-chain owns the fourteen AUX input lanes (two per
REC/LIB/RAD/WX/EMP/SYS/PATCH), a stereo send sum, two convolver channels and one
stereo wet return. The post-fader sends fan out only from exact owned strip
playback streams; the effect returns once to the existing MAIN sum, before
its master monitor/output. Dry source and pre-fader CUE paths remain unchanged.
The owner verifies exact process/node/port identities, tagged link pairs and
all gain readbacks; MAIN and the effect return may never become input sends.
No graph or extra polling exists while the effect is inactive beyond the
existing speaker session's control tick. The same-user local command socket
accepts only an exact current session epoch and bounded preset/send/return/
enabled requests and emits owner readback, not optimistic screen values.

The fixed LIGHT/SMALL/MEDIUM/LARGE/DRONE presets use locally generated,
deterministic **wet-only** stereo reflection/decay kernels, bounded from
0.32 to 2.2 seconds, not an external recording or a musical drone. The sparse
measurement response is separate from these room presets. This is not a claim
of TX-6 algorithm or sonic equivalence; actual room taste remains for operator
review. Multiple loud strips still require normal gain staging; no limiter or
compressor is silently inserted. The existing session must be restarted in the
normal explicit manner to expose this new owner. No automatic activation or
hardware configuration is introduced. The separately reusable UI adapter
`MediaDeckPx6FxOneOwner` consumes that exact epoch/readback; visible screen
controls need an explicit binding to it.

Native qualification (disposable graph, no audio hardware):
- `bash tests/media/run_px6_fx1_private.sh` — exact seven-lane zero/send/return,
  known four-reflection impulse response, per-strip mute, feedback refusal and
  teardown.
- `bash tests/media/run_px6_fx1_owner_private.sh` — real generated room kernels,
  same-user command/QML request roundtrip, preset replacement, active/bypass/
  zero-return, foreign gain and exact link-loss retirement, dry continuity and
  selected speaker readiness.

### PX-6 PATCH IN // SPLIT

The same physical TRS PATCH IN can request stereo, one-tip mono, or SPLIT.
SPLIT requires a real two-channel source and does not invent a second strip.
Tip and ring are independently weighted and mixed into one centered stereo
pair before the existing patch fader; balance -1 is tip only, 0 is an
equal half-weight sum, +1 is ring only. A mono cord still caps the effective
input to mono; no split controls are acknowledged in that mode.

The existing route process creates one local native filter-chain only for
an exact selected SPLIT receipt. It validates the producer epoch, explicit
speaker, target and both stream/port identities, four tagged links and
confirmed complementary gains. A route change, foreign link/control, or
unplug ends that matrix only; adjacent sources, system device and master
gain are not changed. The same process receives bounded balance requests
and returns actual readback; no extra idle polling worker or plugin install.

### PX-6 FX II // exact native insert rack

An explicitly started PX-6 speaker session now uses one shared native
filter-chain client for the six regular strips, PATCH and MAIN. Each strip
retains its own exact ingress and playback stream (including the existing
fader/mute). A private pre-MAIN sum receives the dry strip outputs and FX I
return, then supplies the canonical MAIN monitor through the MAIN insert.
The normalized master remains on that canonical monitor, and pre-fader CUE
still uses each raw ingress monitor. No hardware or desktop default gain is
written. An existing session must be stopped and explicitly restarted to
obtain the new processing capability; `--legacy-dry` selects the prior
direct loopbacks if desired.

FX II accepts one declared target and one supported mode at a time. FILTER
uses bounded native low-pass/high-pass biquads: the center cutoff position
has unity dry bypass, lower positions are low-pass, upper positions are
high-pass; resonance is bounded Q. TREMOLO is one stereo-phase-coherent sine
LFO, with 80% modulation depth and rate from 0.5 to 12 Hz. DISTORTION is
explicit hard clipping with four bounded drive/ceiling pairs, not a modeled
analog or proprietary TX-6 algorithm. Crusher, compressor, and Freeze are
not implemented by this stock rack and do not gain audio authority.

The existing FX I request socket and owner tick also service FX II exact
target/mode/settings requests and confirmed readback. No independent client
or always-running UI worker is added. Target changes restore the former
insert to unity dry; invalid/stale requests are refused. Foreign control
mutation is refused and only the exact owned rack may restore its own dry
baseline. A lost native link/identity fails the explicit session closed.
The existing numeric playback meters are admitted only as passive
peak observers pinned to the exact strip playback serial; arbitrary
additional output routes are not treated as part of the insert.

A disposable indicative two-second CPU sample over the native workers
and private PipeWire/WirePlumber processes observed legacy 8 workers
(including physical output), 0% idle / 1% all seven active, versus rack
2 workers, 2% idle / 3% active of one CPU core. This is a small but
nonzero processing overhead; not a host-wide performance guarantee.

### PX-6 per-track conditioning // exact native readback

A newly started native rack supplies the six regular track processors
(REC, LIB, RAD, WX, EMP, SYS); PATCH remains its existing separate input
strip. Each track owns software trim ±18 dB, the existing signed filter
cutoff choices (negative LP, positive HP, zero off), and three-band EQ
gain ±18 dB. The chosen Post Apollo EQ baseline is a 100 Hz low shelf,
1 kHz mid bell (Q 1), 8 kHz high shelf; shelf Q .707. These are our
documented settings, not asserted proprietary TX-6 frequencies.
A post-insert stereo PAN/balance uses unity at center, attenuates the
opposite lane toward either endpoint and never invents a second signal.

Order: raw ingress (pre-CUE) → software trim → signed filter → EQ →
selected FX II insert → stereo balance → existing fader/mute →
post-fader FX I sends and pre-MAIN sum → MAIN master/output. Neutral
trim/filter/EQ uses an exact direct path, with center balance unity.
Trim is not a physical microphone preamp or the existing fader, and
positive trim/EQ may consume headroom. Native signal verification is
at the private 48 kHz graph; the actual cutoff parameter remains bounded
by the selected list and the graph's available audio bandwidth.

The same FX owner socket accepts one exact track/complete bounded
settings request and returns verified readback. Rapid physical detents
coalesce per track without using pending intent as the displayed value;
draft controls from an old/no-rack session never automatically become
live. Track gain, EQ, filter and balance stay independent when the
FX I/II bank is bypassed. The compressor page remains a clearly dry
preview. Foreign route/control mutation refuses further changes and
restores only the exact owner's neutral rack where possible; confirmed
track readbacks reflect that reset.

Indicative isolated two-second sample with the conditioning extension:
legacy 8 workers (including speaker) 0.5% idle / 1.5% all seven active
of one CPU core; native rack 2 workers 5% idle / 5% active. Stock graph
branches still compute inside an explicitly running session even when
their output is bypassed, so this is meaningful additional DSP work.
No rack runs by opening the instrument alone. The original
`--legacy-dry` explicit session fallback remains available; optimization
of the internal optional processing path is separate from exact custody.
