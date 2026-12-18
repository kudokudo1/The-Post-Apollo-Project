// Stage in a fresh isolated D-Bus, Wayland and PipeWire fixture; never run against host audio.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "widgets"

ShellRoot {
    id: h
    MediaDeckW { id: deck; selectedOutput: Quickshell.screens.length ? Quickshell.screens[0] : null; menuOpen: true }
    TestCase { id: input; when: false }
    Process { id: switchTrack }
    property int phase: 0
    property int ticks: 0
    property real originalA: -1
    property real originalB: -1
    property real observedA: -1
    property bool originalMuteA: false
    property bool originalMuteB: false
    property string serial: ""
    property string ownedSocket: ""
    function socketBounds(item) {
        const p=item.mapToItem(deck.contentItem,0,0);
        return [p.x,p.y,item.width,item.height].join("/");
    }
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioOutStream) : []
    PwObjectTracker { objects: h.nodes }
    function find(item, key) {
        if (!item) return null;
        if (item.objectName === key) return item;
        for (const child of item.children || []) {
            const found = find(child,key);
            if (found) return found;
        }
        return null;
    }
    function click(key) { input.mouseClick(key,key.width/2,key.height/2); }
    function check(v, label) {
        if (!v) { console.error("EMPRESS_UI_FAIL",phase,label); Qt.exit(1); return false; }
        return true;
    }
    Timer {
        interval: 110; repeat: true; running: true
        onTriggered: {
            if (++h.ticks > 150) { h.check(false,"deadline"); return; }
            const a=h.nodes.find(n=>n.properties["node.name"]==="post-apollo-exact-alpha");
            const b=h.nodes.find(n=>n.properties["node.name"]==="post-apollo-exact-beta");
            const gain=deck.empressStream;
            const choose=h.find(deck.contentItem,"mediaDeckEmpressAudio_choose");
            const mute=h.find(deck.contentItem,"mediaDeckEmpressAudio_mute");
            const vol=h.find(deck.contentItem,"mediaDeckEmpressAudio_volume");
            const fader=h.find(gain,"mpris-explicit-volume-slider");
            if (h.phase===0) {
                if (!(a && b && a.ready && b.ready && a.audio && b.audio && a.audio.volume > .1 && b.audio.volume > .1)) return;
                const button=h.find(deck.contentItem,"mediaDeckModeRow")?.children.find(n=>n.label==="USE MPRIS");
                const owned=h.find(deck.contentItem,"hifi-owned-refresh");
                if (!button || !owned) return;
                if (!h.check(owned.label==="HI-FI UNAVAILABLE" && owned.moldedKeyUnpowered && !owned.available,
                        "MPD readout is a solid unavailable button")) return;
                const ownedRail=h.find(deck.contentItem,"hifi-owned-volume-fader");
                if (!h.check(ownedRail && Math.abs(owned.mapToItem(ownedRail,0,owned.height/2).y-ownedRail.height/2)<0.6,
                        "MPD button is vertically centered on the volume rail")) return;
                h.ownedSocket=h.socketBounds(owned);
                h.click(button);
                if (deck.transportMode!=="mpris") return;
                h.originalA=a.audio.volume; h.originalB=b.audio.volume;
                h.originalMuteA=a.audio.muted; h.originalMuteB=b.audio.muted;
                h.phase++;
            } else if (h.phase===1 && gain.canChoose) {
                if (!h.check(!gain.ticket && !mute.available && !vol.available, "not auto matched; no writes")) return;
                const railPicker=h.find(gain,"mpris-explicit-volume-choose");
                if (!h.check(railPicker && railPicker.moldedInkStates && railPicker.available
                        && h.socketBounds(railPicker)===h.ownedSocket && fader
                        && Math.abs(railPicker.mapToItem(fader,0,railPicker.height/2).y-fader.height/2)<0.6,
                        "Empress chooser is molded and uses same socket as MPD")) return;
                h.click(mute);
                h.click(railPicker);
                h.phase++;
            } else if (h.phase===2 && gain.pick(a)) {
                h.phase++;
            } else if (h.phase===3 && gain.chosen===a) {
                if (!h.check(a.audio.volume===h.originalA && b.audio.volume===h.originalB
                        && a.audio.muted===h.originalMuteA && b.audio.muted===h.originalMuteB, "writes on selection")) return;
                h.serial=String(a.properties["object.serial"]);
                h.click(vol);
                if (!h.check(fader.activeFocus && fader.enabledSlider, "VOLUME did not focus real fader")) return;
                const track=h.find(fader,"selectorHorizontalTrack");
                if (!h.check(track && track.width>100, "native horizontal track missing")) return;
                input.mousePress(track,track.width-2,track.height/2);
                input.mouseMove(track,track.width*0.4,track.height/2,20,Qt.LeftButton);
                input.mouseRelease(track,track.width*0.4,track.height/2);
                h.phase++;
            } else if (h.phase===4 && a.audio.volume>0.25 && a.audio.volume<0.58) {
                h.observedA=a.audio.volume;
                if (!h.check(b.audio.volume===h.originalB, "second stream volume changed")) return;
                h.click(mute);
                h.phase++;
            } else if (h.phase===5 && a.audio.muted!==h.originalMuteA) {
                if (!h.check(b.audio.muted===h.originalMuteB, "second stream muted")) return;
                h.click(mute);
                h.phase++;
            } else if (h.phase===6 && a.audio.muted===h.originalMuteA) {
                const track=h.find(fader,"selectorHorizontalTrack");
                input.mousePress(track,track.width*0.8,track.height/2);
                if (!h.check(fader.stepGestureActive, "new volume gesture did not start")) return;
                switchTrack.exec(["/usr/bin/busctl","--user","call","org.mpris.MediaPlayer2.HifiFixture",
                                  "/org/mpris/MediaPlayer2","org.postapollo.EmpressFixture","SwitchTrack"]);
                h.phase++;
            } else if (h.phase===7 && !gain.ticket) {
                const track=h.find(fader,"selectorHorizontalTrack");
                input.mouseRelease(track,track.width*0.8,track.height/2);
                if (!h.check(!gain.setGain(19) && !gain.toggleMute() && a.audio.volume===h.observedA
                        && !fader.stepGestureActive && b.audio.volume===h.originalB
                        && b.audio.muted===h.originalMuteB, "stale track target wrote")) return;
                h.click(choose);
                h.phase++;
            } else if (h.phase===8 && gain.pick(a)) {
                h.phase++;
            } else if (h.phase===9 && gain.chosen===a) {
                console.info("EMPRESS_UI_WAIT_REMOVE");
                h.phase++;
            } else if (h.phase===10 && !a && b) {
                if (!h.check(!gain.ticket && !gain.setGain(12) && !gain.toggleMute(), "retired stream wrote")) return;
                console.info("EMPRESS_UI_WAIT_REPLACE");
                h.phase++;
            } else if (h.phase===11 && a && a.ready && a.audio && b) {
                if (!h.check(String(a.properties["object.serial"])!==h.serial && !gain.ticket
                        && !gain.setGain(16) && !gain.toggleMute()
                        && b.audio.volume===h.originalB && b.audio.muted===h.originalMuteB, "replacement inherited ticket")) return;
                console.info("EMPRESS_UI_NATIVE_PASS");
                Qt.quit();
            }
        }
    }
}
