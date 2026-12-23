#!/usr/bin/env python3
"""B4 read-only Media bridge contracts; live MPD/MPRIS runtime unverified."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
bridge = (ROOT / "services/hub/ApolloHubLiveBridge.qml").read_text(encoding="utf-8")
policy = (ROOT / "services/hub/ApolloHubMediaPolicy.js").read_text(encoding="utf-8")
headless = (ROOT / "services/media/HeadlessMediaController.qml").read_text(encoding="utf-8")
mpris = (ROOT / "services/media/MprisPlaybackAdapter.qml").read_text(encoding="utf-8")
deck = (ROOT / "widgets/MediaDeckW.qml").read_text(encoding="utf-8")
media_dock = (ROOT / "modules/Mediaplayer.qml").read_text(encoding="utf-8")
shell = (ROOT / "shell.qml").read_text(encoding="utf-8")
workflow = (ROOT / ".github/workflows/apollo-hub-live-bridge.yml").read_text(encoding="utf-8")

for needle in (
    "import Quickshell.Services.Mpris",
    'import "ApolloHubMediaPolicy.js" as MediaPolicy',
    "property var mediaControllerSource: null",
    'property string selectedMprisBusName: ""',
    "onMediaControllerSourceChanged: mediaObservedAtMs = 0",
    "target: bridge.mediaControllerSource",
    "function onSnapshotChanged()",
    'bridge.mediaControllerSource.pendingAction === "snapshot"',
    'bridge.mediaControllerSource.errorText === ""',
    "readonly property var mpdSnapshot: MediaPolicy.mpdSnapshot(",
    "readonly property var mprisPlayers: Mpris.players.values.filter(",
    "org.mpris.MediaPlayer2.playerctld",
    "readonly property var selectedMprisPlayer:",
    "p.dbusName === bridge.selectedMprisBusName",
    "selectedMprisPlayer.playbackState === MprisPlaybackState.Playing",
    "selectedMprisPlayer.playbackState === MprisPlaybackState.Paused",
    "selectedMprisPlayer.playbackState === MprisPlaybackState.Stopped",
    "readonly property var mprisSnapshot: MediaPolicy.mprisSnapshot({",
    "readonly property var mediaSnapshot:",
    "interval: 5000",
    "running: bridge.mediaControllerSource !== null",
):
    assert needle in bridge, f"Missing Media bridge seam: {needle}"
for needle in (
    "function mpdSnapshot(", "function mprisSnapshot(",
    "MAX_MPD_AGE_MS = 15000", '"selection-required"',
    '"player-missing"', "ownedByController: usable",
    "lastKnownLoadedTitle:", "audibleOutputVerified: false",
):
    assert needle in policy, f"Missing Media safety contract: {needle}"
for needle in (
    "property var snapshot: null", "property string pendingAction:",
    "property string errorText:", 'pendingAction === "snapshot"',
    "snapshot = payload.result;",
):
    assert needle in headless, f"Headless controller seam moved: {needle}"
for needle in (
    "readonly property var availablePlayers:",
    "readonly property var activePlayer:",
    "selectedBusName",
    "Mpris.players.values",
):
    assert needle in mpris, f"MPRIS adapter seam moved: {needle}"
assert "HeadlessMediaController {" in deck
assert "MprisPlaybackAdapter {" in deck
# The references stay on the existing dock/deck. No duplicate controller or
# implicit MPRIS selection is introduced by the shell.
# Browsing may use another controller while playback continues on the
# confirmed route. Verify the actual route boundary, not the stale deck ID.
assert "readonly property var hubMediaController: playbackController" in deck
assert "readonly property var hubMediaController: headless" not in deck
assert 'playbackController: splitRadioView ? splitRadioMpd : splitLibraryView ? ownedMpd' in deck
assert ': loadedMpdRoute === "shared" ? sharedMpd' in deck
assert ': (loadedMpdRoute === "owned" || (dedicatedConfigured && ownedMpd.permittedRoute)) ? ownedMpd : sharedMpd' in deck
assert "pendingLoadController !== controller" in deck
assert "controller.permittedRoute && controller.routeKey === pendingLoadRouteKey" in deck
assert "!exactRoute || !validIdentity || !matchesLoadRef(acknowledged, expected)" in deck
assert "!matchesLoadRef(accepted?.ref, expected)" in deck
assert "actual.source !== expected.source" in deck
assert 'actual.source === "radio-browser" && uuid.test(actual.id) && uuid.test(expected.id)' in deck
assert "readonly property string hubSelectedMprisBusName: mediaAdapter.selectedBusName" in deck
assert "readonly property var hubMediaController: deckPanel.hubMediaController" in media_dock
assert "readonly property string hubSelectedMprisBusName:" in media_dock
assert "deckPanel.hubSelectedMprisBusName" in media_dock
assert "Mediaplayer {" in shell
assert "id: sharedMediaDock" in shell
assert "mediaControllerSource: sharedMediaDock.hubMediaController" in shell
assert "selectedMprisBusName: sharedMediaDock.hubSelectedMprisBusName" in shell
assert "mpdDockSource: sharedMediaDock" in shell
# Reuse the one dock's 2s mpc observation instead of adding another poller.
for marker in ("readonly property string hubMpdPlaybackState:",
               "readonly property string hubMpdCurrentTrack:",
               "readonly property double hubMpdObservedAtMs:",
               "lastMpdObservedAtMs = Date.now()",
               'command: ["mpc", "-f", "%artist% - %title%", "status"]',
               "interval: 2000"):
    assert marker in media_dock, f"Existing MPD dock seam missing: {marker}"
assert "property var mpdDockSource: null" in bridge
assert "readonly property var dockMpdObservation:" in bridge
assert "bridge.dockMpdObservation" in bridge
assert "bridge.mpdDockSource !== null" in bridge
# MPD status fields must arrive atomically and advance the freshness clock
# together. A 2-second read arriving after the previous 5-second Hub tick
# must never be classified as a future/invalid observation.
assert "readonly property var hubMpdObservation: mediaDock.lastValidMpdObservation" in media_dock
assert "property var lastValidMpdObservation: null" in media_dock
assert "const parsed = MpdStatus.parseStatus(output)" in media_dock
assert "if (!parsed)" in media_dock
assert "lastValidMpdObservation = ({" in media_dock
assert media_dock.index("lastMpdObservedAtMs = Date.now()") < media_dock.index("lastValidMpdObservation = ({")
assert 'import "../services/media/MediaDockMpdStatus.js" as MpdStatus' in media_dock
assert "mpdDockSource ? mpdDockSource.hubMpdObservation : null" in bridge
assert "function onHubMpdObservationChanged()" in bridge
assert "bridge.observationNowMs = Date.now();" in bridge
assert "onMpdDockSourceChanged: bridge.observationNowMs = Date.now()" in bridge
assert "HeadlessMediaController {" not in media_dock
assert "MprisPlaybackAdapter {" not in media_dock
assert "HeadlessMediaController {" not in shell
assert "MprisPlaybackAdapter {" not in shell
assert "selectNextPlayer()" not in shell
# No second controller, MPRIS write, process or playback command in the Hub.
for forbidden in (
    "HeadlessMediaController {", "MprisPlaybackAdapter {",
    "Process {", "FileView {", "mediaControllerSource.refresh(",
    "mediaControllerSource.transport(", "mprisPlayer.play(",
    "selectedMprisPlayer.play(", "selectedMprisPlayer.pause(",
    "selectedMprisPlayer.next(", "Quickshell.execDetached(",
):
    assert forbidden not in bridge, f"Hub must remain read-only: {forbidden}"
for forbidden in ("function play(", "function stop(", "function run(",
                  "function transport(", "function selectPlayer("):
    assert forbidden not in policy, f"Projection must not control media: {forbidden}"
for needle in (
    '"services/hub/ApolloHubMediaPolicy.js"',
    '"services/media/HeadlessMediaController.qml"',
    '"services/media/MprisPlaybackAdapter.qml"',
    '"tests/hub/test_apollo_hub_media_bridge.py"',
    '"tests/hub/test_apollo_hub_media_policy.cjs"',
    "python3 tests/hub/test_apollo_hub_media_bridge.py",
    "node tests/hub/test_apollo_hub_media_policy.cjs",
):
    assert needle in workflow, f"B4 CI missing: {needle}"
print("ApolloHub B4 Media shared bridge static contracts passed")
