# Weather Radio: independent backend candidate

There is no shell startup hook, fixed device default, or UI route here. The
existing Weather controls and shared radio stay unchanged until the user
explicitly chooses the new route. Do not silently attach to, move, or stop an
already-playing shared station.

A future UI owner should keep the client alive outside its visual Loader,
start the Weather-only process only after an explicit choice of the exact
current output name and serial, and verify the returned PID/birth identity.
Use only the dedicated `owned-weather-radio.sock` helper and `weather-radio`
client. Losing that peer makes the UI unavailable; it is not a fallback to
shared MPD or the system output’s gain. Never persist or automatically replay
a station while enabling, switching, reopening, or after a restart.

1. Use the existing Radio Browser directory semantics. Search is observational.
2. Select/Load with current owner epoch and generation. Load stages a station
   only; it does not add an MPD entry or create/start a stream.
3. Play is a separate command with the freshly confirmed exact stage and
   source-qualified station reference (or the exact confirmed queue item for
   explicit resume). Pause and Stop require current owner state and the
   backend's verified active track. Storage contains no radio play state.
4. Request `weather_gain_read`/`weather_gain_set` only through the verified
   Weather peer, using its separate gain epoch. This is the private daemon's
   MPD software volume, not a device, default, or shared master volume.
5. A Deck display may consume the Weather owner's sanitized status and named
   stream without constructing or opening Weather Station's Radio views.

Native proof uses two private MPD daemons, a hardware-inaccessible virtual
PipeWire sink, a synthetic directory/relay, and an injected private test
graph pin. It does not substitute for testing the user’s selected physical
output or for separate UI activation review.

Run in a disposable namespace:
`PA_WEATHER_RADIO_TEST=DISPOSABLE_ONLY bash tests/media/run_weather_radio_owned_native.sh`.

## Explicit Weather panel selection

Weather RADIO still opens in Shared mode. In the full RADIO view or its
directory, choose **SHARED OUT**, cycle to a named verified output, then press
**START SEPARATE**. Opening the picker does not start the owner, select a default
output, or change playback. Choose a station and **LOAD**, then press **PLAY**
separately. The minus and plus keys change only the Weather owner's gain.
Both Weather Radio views use the same process and the same playback state.
Switching controls back to Shared never stops the separate stream; stop it
explicitly before leaving the separate controls if you want it quiet. No UI
setting persists this choice or starts audio on a subsequent shell launch.

For the additional mounted, hardware-free click witness, add
`PA_MOUNT_WEATHER_ROUTE=1` to the disposable native test command. This uses a
test-only provider and guarded relay fixture, actual isolated MPD and PipeWire,
and no host audio hardware, real station network, or installed configuration.
Add `PA_WEATHER_ROUTE_TEST_DECK=1` for the lower Deck pointer/keyboard
witness (`PA_WEATHER_TEST_DECK_WIDTH=360` or `520`); this additional test
compiles the private Qt 6 Test/Quick/QML keyboard probe with a C++ compiler.

Hi-Fi cycles Library → Radio → YouTube → Preset → **Weather** in its
source button. Weather displays the separate owner's verified state and
volume without switching playback or moving the bottom controls.
**OPEN WEATHER RADIO** opens the existing Weather Radio terminal pane,
which keeps its own verified gain and playback controls. Opening that
view does not start the separate owner; use **START SEPARATE** there if
needed. Neither Hi-Fi nor Weather queues are combined.

While **Weather** is selected in Hi-Fi, its original bottom Play, Pause
and Stop keys serve only a verified separate Weather owner. There is no
fallback to Hi-Fi when Weather is unavailable. Load a station in Weather
first. Play applies only to the exact current staged or loaded Weather
station. Changing the cue or leaving Weather while a key is held cancels
that gesture. Pause and Stop target the item that Weather has confirmed
is playing. Outside Weather the same keys return to Hi-Fi or Empress.

Seek, skip and lower volume remain in place but unavailable in Weather.
Use the original Weather Radio controls for Weather gain, selecting an
output or loading a station. Changing the browser source never plays,
stops, or transfers either stream on its own.
