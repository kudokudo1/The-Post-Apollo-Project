// Stage at the checkout root and run only with a disposable D-Bus and PipeWire graph.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "services/media"
import "widgets"

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property real volumeA: -1
    property real volumeB: -1
    property string serial: ""
    MprisPlaybackAdapter { id: player; selectedBusName: "org.mpris.MediaPlayer2.HifiFixture" }
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioOutStream) : []
    PwObjectTracker { objects: root.nodes }
    FloatingWindow {
        visible: true
        implicitWidth: 420
        implicitHeight: 320
        MediaDeckMprisStreamGain {
            id: gain
            width: 370
            height: 34
            anchors.bottom: parent.bottom
            player: player.activePlayer
        }
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function fail(reason) {
        console.error("MPRIS_FADER_FAIL", phase, reason);
        Qt.quit();
    }
    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            if (++ticks > 200) { fail("timeout"); return; }
            const a = nodes.find(n => n.properties["node.name"] === "post-apollo-exact-alpha");
            const b = nodes.find(n => n.properties["node.name"] === "post-apollo-exact-beta");
            if (phase === 0 && gain.playableSelection && a && b && a.ready && b.ready && a.audio && b.audio) {
                volumeA = a.audio.volume;
                volumeB = b.audio.volume;
                const choose = find(gain, "mpris-explicit-volume-choose");
                if (!choose || !choose.available || gain.audio) { fail("armed on open"); return; }
                choose.leftClicked(null);
                phase++;
            } else if (phase === 1 && gain.pick(a)) {
                phase++;
            } else if (phase === 2 && gain.chosen === a) {
                if (a.audio.volume !== volumeA || b.audio.volume !== volumeB) { fail("write on pick"); return; }
                serial = String(a.properties["object.serial"]);
                const fader = find(gain, "mpris-explicit-volume-slider");
                if (!fader || !fader.enabledSlider || !gain.setGain(37)) { fail("setter refused"); return; }
                phase++;
            } else if (phase === 3 && a && Math.abs(a.audio.volume - .37) < .015) {
                if (b.audio.volume !== volumeB) { fail("other node changed"); return; }
                player.selectedBusName = "";
                if (gain.ticket || gain.setGain(15)) { fail("changed player wrote"); return; }
                player.selectedBusName = "org.mpris.MediaPlayer2.HifiFixture";
                find(gain, "mpris-explicit-volume-choose").leftClicked(null);
                phase++;
            } else if (phase === 4 && gain.pick(a)) {
                phase++;
            } else if (phase === 5 && gain.chosen === a) {
                console.info("MPRIS_FADER_WAIT_REMOVE");
                phase++;
            } else if (phase === 6 && !a && b) {
                if (gain.ticket || gain.setGain(12) || b.audio.volume !== volumeB) {
                    fail("removed node retargeted"); return;
                }
                console.info("MPRIS_FADER_WAIT_REPLACE");
                phase++;
            } else if (phase === 7 && a && b && a.ready && a.audio) {
                if (String(a.properties["object.serial"]) === serial || gain.ticket || gain.setGain(16)
                        || b.audio.volume !== volumeB) { fail("new node inherited old ticket"); return; }
                console.info("MPRIS_FADER_NATIVE_PASS");
                Qt.quit();
            }
        }
    }
}
