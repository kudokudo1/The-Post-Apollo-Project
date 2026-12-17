// Disposable Wayland + null PipeWire graph only. Does not play media.
import QtQuick
import Quickshell
import "widgets"
import "services/media"

ShellRoot {
    id: test
    property int phase: 0
    property string firstPeer: ""
    property var originalGain: null
    property string folder: Quickshell.env("HIFI_FIXTURE_LIBRARY")
    property bool isOpen: false
    DedicatedHifiSetupOwner {
        id: owner
        settingsPath: Quickshell.env("HIFI_FIXTURE_SETTINGS")
        localOpen: test.isOpen && deck.transportMode === "mpd"
        librarySelected: deck.catalogSource === "local-mpd"
    }
    MediaDeckW {
        id: deck
        panelWidth: Number(Quickshell.env("HIFI_FIXTURE_WIDTH")) || 520
        menuOpen: test.isOpen
        dedicatedSetupOwner: owner
        selectedOutput: Quickshell.screens[0]
    }
    function find(item,name) {
        if (!item) return null
        if (item.objectName===name) return item
        for (const c of Array.from(item.children || []).concat(Array.from(item.data || []))) { const v=find(c,name); if(v)return v }
        return null
    }
    function assert(ok,message) { if (!ok) throw Error(message) }
    Timer {
        interval: 150; running: true; repeat: true
        onTriggered: {
            if (phase===0) {
                if (!owner.preferenceReady) return
                test.assert(!owner.running && !owner.dedicatedRequested,"startup is inert")
                test.isOpen=true
                phase=1
            } else if (phase===1) {
                const setup=test.find(deck.contentItem,"mediaDeckHifiSetup")
                if (!setup || !owner.suggestedOutput) return
                test.assert(!owner.running,"first open cannot auto-start")
                const source=test.find(deck.contentItem,"mediaDeckCatalogSourceKey")
                test.assert(!!source,"existing catalog source button present")
                for (const key of ["radio-browser","youtube","direct-stream"]) {
                    source.triggered(null)
                    test.assert(deck.catalogSource===key && !owner.running && !setup.visible,"other sources retain normal routes")
                }
                deck.catalogSource="local-mpd"
                const out=test.find(setup,"mediaDeckHifiOutput")
                const start=test.find(setup,"hifi-start-once")
                const folderButton=test.find(setup,"hifi-select-folder")
                test.assert(out.visible && start.visible && folderButton.visible && out.width===start.width
                            && out.y<start.y && start.y<folderButton.y, "three equal-width Music Browser rail controls")
                test.assert(out.width >= 70 && setup.x>=0 && setup.y>=0 &&
                            setup.x+setup.width<=setup.parent.width+0.5 &&
                            folderButton.y+folderButton.height+setup.y<=setup.parent.height+0.5,
                            "right rail stays inside the actual Music Browser at " + deck.panelWidth)
                test.assert(!owner.running,"returning without confirmed discovery cannot start")
                setup.acceptDiscovery({folder:test.folder,sharedStopped:false})
                test.assert(!owner.running,"active or unknown shared MPD keeps its route")
                setup.acceptDiscovery({folder:test.folder,sharedStopped:true})
                phase=2
            } else if (phase===2) {
                const gain=test.find(deck.contentItem,"mediaDeckOwnedGain")
                const slider=test.find(gain,"hifi-owned-volume-fader")
                if (!owner.ready || !slider?.enabledSlider) return
                test.assert(owner.preference.enabled && !!owner.preference.key && !owner.preference.serial,"never persist serial")
                test.assert(slider.currentValue===100,"opening did not write gain")
                test.firstPeer=owner.peer
                const attached=deck.playbackController
                const source=test.find(deck.contentItem,"mediaDeckCatalogSourceKey")
                for (const expected of ["radio-browser","youtube","direct-stream","local-mpd"]) {
                    source.triggered(null)
                    test.assert(deck.catalogSource===expected && deck.playbackController===attached &&
                                gain.dedicatedOwnerPeer===test.firstPeer && slider.enabledSlider,
                                "browse changed authenticated playback or gain: " + expected)
                }
                slider.requestStepDelta(-1)
                phase=3
            } else if (phase===3) {
                const gain=test.find(deck.contentItem,"mediaDeckOwnedGain")
                if (!gain?.available || gain.gain!==99) return
                test.isOpen=false
                phase=4
            } else if (phase===4) {
                test.assert(owner.running && owner.peer===test.firstPeer,"closing deck preserves owner and stream scope")
                test.isOpen=true
                phase=5
            } else if (phase===5) {
                const setup=test.find(deck.contentItem,"mediaDeckHifiSetup")
                if (!setup || !owner.ready) return
                owner.stop()
                phase=6
            } else if (phase===6) {
                if (owner.running) return
                const gain=test.find(deck.contentItem,"mediaDeckOwnedGain")
                test.assert(!gain?.available,"retiring the owner disables the fader without substituting a shared target")
                test.assert(owner.dedicatedRequested && !owner.ready,"offline does not fall back")
                test.isOpen=false
                phase=7
            } else if (phase===7) {
                test.assert(!owner.running,"not restarted while closed")
                test.isOpen=true
                phase=8
            } else if (phase===8) {
                if (!owner.ready) return
                test.assert(owner.peer!==test.firstPeer,"reopening remembers and starts new exact owner")
                console.info("HIFI_SETUP_NATIVE_PASS Library auto discovery, right rail isolated to MPD, gain 100->99, close retains, stop no fallback, reopen new owner")
                owner.stop()
                phase=9
            } else if (phase===9 && !owner.running) {
                Qt.quit()
            }
        }
    }
}
