# Hi-Fi local MPD // independent volume opt-in

The normal HI-FI / MPD button still uses the existing shared backend. Its Hi-Fi fader is deliberately unavailable rather than changing Weather or the system output. As an **operator opt-in**, the separate foreground owner below gives the local Hi-Fi Deck its own MPD process and software volume. Nothing here runs from startup or opens automatically.

## Choose the target and start the owner

1. On the machine you mean to use, choose one existing PipeWire output and note its exact `node.name` and numeric `object.serial`:

   ```sh
   pw-dump | jq -r '.[] | .info.props? // empty |
      select(."media.class" == "Audio/Sink") |
      [."node.name", ."object.serial", ."node.description"] | @tsv'
   ```

2. From the Post Apollo checkout, explicitly start the owner. Substitute the real directory and both output identifiers from step 1. Keep the foreground terminal open.

   ```sh
   python3 -B scripts/media/dedicated_hifi_owner.py --run \
     --music-directory "$HOME/Music" \
     --sink-node 'EXACT-NODE-NAME' --sink-serial EXACT-SERIAL
   ```

3. Once the owner prints READY, set `POST_APOLLO_HIFI_DECK_OWNED=1` in the environment of **your normal Quickshell launcher**, then reload/relaunch by your usual method. This is a process environment flag, not a command to run by itself. The Hi-Fi Deck’s MPD tab uses the dedicated socket for both playback and its volume; a missing owner leaves that route unavailable rather than silently controlling another player. No need to set the Mixer’s separate experimental UI flag to use the slider on the Deck itself.

The launch requires a normal user-owned Linux runtime, the native PipeWire graph, MPD with its PipeWire output, and an absolute canonical local library path. Library and playlists are local-only; the owner has a disposable index and does not autoplay. This profile does not support Radio or YouTube; Weather and all other clients keep the shared controller. To go back, stop the foreground owner with Ctrl+C and remove/unset the flag before relaunching your normal shell. On graph loss, choose fresh output identifiers and run explicitly again. An existing or stale dedicated endpoint is refused rather than removed automatically.

## Isolation and verification

The explicit output tuple is validated on the same authenticated graph that the MPD child connects to. The graph is pinned by a private Unix-socket hard link and a pidfd, preventing name/serial reuse by a restarted daemon from redirecting the owner. Child-only stream rules also forbid fallback, reconnect or move to a competing output. No PipeWire default, Weather/Radio socket, desktop configuration or existing MPD is changed. Dedicated software gain keeps the existing owner epoch, process/configuration checks, Unix peer credentials and readback.

`bash tests/media/run_owned_hifi_foreground_witness.sh --isolated-fixture` tests a wrong serial, read/write and stale gain epoch, radio refusal, non-use of the competing shared socket, and safe retirement after PipeWire stops. It never plays MPD media. Separate private Qt/Wayland verification mounted the real Deck against this owner and exercised slider 41→42 without playback. Actual playback on a user’s chosen real device is not part of these checks; existing #4254 qualified the no-fallback stream rules separately with disposable synthetic media.
