# Set up independent Hi-Fi directly from the Deck

Open **Hi-Fi / MPD → SETUP** next to the volume. Setup proposes your existing shared MPD music root when the local backend can verify one canonical local folder, using only the read-only listmounts command. It does not read tracks, databases or playlists. If the root cannot be verified, choose a folder instead; it never guesses. The output picker can suggest the current verified system output, but selecting it here never changes the default. Choose a specific local music folder, not the whole home directory.

- **START ONCE** starts a separate local MPD owner for the chosen output. The Deck gains volume control only after the exact owner responds. Nothing plays until requested.
- **ENABLE AUTO** remembers the chosen library and a stable, unambiguous hardware-output identity. It starts on a later opening of **Hi-Fi / MPD**, not at login. The current PipeWire serial is rediscovered and never persisted. If a saved device is unavailable or cannot be uniquely verified, use Setup to choose again; no output is substituted.
- **STOP** stops this owner only. **USE SHARED** explicitly returns the Deck to its legacy shared route and disables the remembered auto preference. Closing the Deck leaves its running local player alone.

Radio, Weather, the system default output, and external players are not changed. The dedicated profile is for local tracks; it does not have the shared controller's radio access. Manual terminal setup remains documented [here](hifi-dedicated-foreground-owner.md), but this path needs no launcher environment edit or Quickshell restart beyond initially loading the code.

Development: `node tests/media/hifi_setup_policy_test.js`, `python3 -B tests/media/hifi_owner_identity_test.py`, and the private native fixture `tests/fixtures/MediaDeckHifiSetupNative.qml`. The native fixture takes disposable library/settings paths in `HIFI_FIXTURE_LIBRARY` and `HIFI_FIXTURE_SETTINGS` and requires a synthetic `apollo-setup-sink` with a distinct `device.serial`. Do not run it against your desktop.

If the local MPD does not disclose its configured root over the local protocol, Setup can suggest a direct folder from a standard same-user MPD configuration that was already in place before the verified process started. Include-based, changed, ambiguous, and otherwise unverified configurations leave the folder unset; choose a folder explicitly if no suggestion is available.
