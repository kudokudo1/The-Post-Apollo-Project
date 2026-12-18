import QtQuick
import QtTest
import "../../../components" as Components
import "../../../components/MediaCassetteDeckState.js" as DeckState

Item {
    width: 400; height: 300
    Components.MediaCassetteArtwork {
        id: live
        width: 280; height: 165
        mediaIdentity: "test-song"
        durationSeconds: 100
        positionSeconds: 0
    }
    Components.MediaCassetteIcon {
        id: mini
        y: 180; width: 32; height: 32
    }
    TestCase {
        name: "MediaCassette"
        when: windowShown
        function init() {
            live.visible = true
            live.playing = false
            live.playbackRate = 1
            live.durationSeconds = 100
            live.positionSeconds = 0
        }
        function test_approved_assets() {
            mini.detailed = false
            mini.cassettePalette = "apollo"
            compare(mini.implicitWidth, 32)
            compare(mini.implicitHeight, 32)
            tryCompare(mini,"status",Image.Ready)
            verify(mini.source.toString().endsWith("mp3-apollo-mini.svg"))
            mini.cassettePalette = "retro-apollo"
            tryCompare(mini,"status",Image.Ready)
            verify(mini.source.toString().endsWith("mp3-retro-apollo-mini.svg"))
            mini.detailed = true
            compare(mini.implicitWidth, 280)
            compare(mini.implicitHeight, 165)
            tryCompare(mini,"status",Image.Ready)
            verify(mini.source.toString().endsWith("mp3-retro-apollo-cassette.svg"))
        }
        function test_tape_geometry() {
            const supply = live.supplyRadius, takeup = live.takeupRadius
            verify(supply > takeup)
            live.positionSeconds = 50
            fuzzyCompare(live.supplyRadius,live.takeupRadius,0.01)
            live.positionSeconds = 100
            fuzzyCompare(live.supplyRadius,takeup,0.01)
            fuzzyCompare(live.takeupRadius,supply,0.01)
            live.durationSeconds = -1
            compare(live.progress,-1)
            fuzzyCompare(live.supplyRadius,live.takeupRadius,0.01)
        }
        function test_observed_state_and_hidden_lifecycle() {
            live.positionSeconds = 10
            live.playing = true
            verify(live.rotating)
            const a = live.supplyAngle
            tryVerify(function() { return live.supplyAngle !== a })
            compare(live.progress,0.1) // animation never invents playback progress
            live.playing = false
            const paused = live.supplyAngle
            wait(100)
            compare(live.supplyAngle,paused)
            live.positionSeconds = 60
            verify(live.supplyAngle !== paused)
            live.playing = true
            live.visible = false
            verify(!live.rotating)
            const hidden = live.supplyAngle
            wait(100)
            compare(live.supplyAngle,hidden)
        }
        function test_deck_observed_projection() {
            const ref = {source:"local-mpd", id:"test.mp3"}
            const loaded = {ref:ref, queueId:"42", item:{title:"Queued"}}
            const session = {observed:true, ownedByController:true, state:"play",
                duration:"100", elapsed:"25", current:{ref:ref, queueId:"42", title:"Playing"}}
            const v = DeckState.project(loaded, session, true, "shared")
            live.mediaIdentity = v.identity
            live.trackTitle = v.title
            live.positionSeconds = v.positionSeconds
            live.durationSeconds = v.durationSeconds
            live.playing = v.playing
            compare(live.progress, 0.25)
            verify(live.rotating)
            const paused = DeckState.project(loaded, Object.assign({}, session, {state:"pause"}), true, "shared")
            live.playing = paused.playing
            compare(live.progress, 0.25)
            verify(!live.rotating)
            const unowned = DeckState.project(loaded, session, false, "shared")
            compare(unowned.positionSeconds, -1)
            verify(!unowned.playing)
        }
        function test_artwork_fallback() {
            live.coverArt = Qt.resolvedUrl("../../../assets/icons/mp3-apollo-mini.svg")
            tryCompare(live,"artworkReady",true)
            live.coverArt = ""
            tryCompare(live,"artworkReady",false)
        }
    }
}
