import QtQuick
import Quickshell
import "widgets"
import "components"
import HifiProof 1.0
ShellRoot {
    id: harness
    Probe { id: native }
    property int volumeRequests: 0
    property int phase: 0
    QtObject {
        id: player
        property bool lengthSupported: true
        property bool positionSupported: true
        property bool canControl: true
        property bool canSeek: true
        property bool isPlaying: false
        property int uniqueId: 7
        property real length: 121
        property real position: 45
        property var metadata: ({"mpris:trackid": "/fixtures/TrackOne"})
    }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (const x of item.children || []) {
            const hit=named(x,name); if (hit) return hit;
        }
        return null;
    }
    function verify(test, message) {
        if (!test) { console.error("HIFI_HORIZONTAL_FAIL " + message); Qt.quit(); return false; }
        return true;
    }
    Window {
        visible: true
        width: 550; height: 400; color: "#19151D"
        MediaDeckSeekBar { id: seek; x: 30; y: 45; width: 390; height: 38; exposed: true; externalMode: true; player: player }
        ApolloMixerHifiFader { id: gain; x: 30; y: 130; width: 390; height: 32; monitoring: false; horizontalPresentation: true }
        ApolloMixerHifiFader { id: legacy; x: 450; y: 30; width: 50; height: 325; monitoring: false; horizontalPresentation: false }
    }
    Timer {
        interval: 150; running: true; repeat: true
        onTriggered: {
            const ss=named(seek,"mediaDeckSeekScale");
            const gs=named(gain,"hifi-owned-volume-fader");
            const vs=named(legacy,"hifi-owned-volume-fader");
            const st=named(ss,"selectorHorizontalTrack");
            const gt=named(gs,"selectorHorizontalTrack");
            const sth=named(ss,"selectorHorizontalThumb");
            const gh=named(gs,"selectorHorizontalThumb");
            const seekReadout=named(seek,"mediaDeckSeekReadout");
            const gainReadout=named(gain,"hifi-owned-refresh");
            if (phase === 0) {
                if (!verify(ss.nativeHorizontalStep && gs.nativeHorizontalStep
                   && !vs.nativeHorizontalStep && st.width>300 && gt.width>200
                   && sth.height>sth.width && gh.height>gh.width
                   && ss.enabledSlider && !gs.enabledSlider
                   && seekReadout.rotation===0 && seekReadout.text.includes("0:45 / 2:01")
                   && gainReadout.rotation===0, "mount or geometry")) return;
                if (!verify(native.pixels(sth) && native.pixels(gh),"paint")) return;
                if (!verify(native.drag(st,1,Math.round(st.width)-1) && player.position===120,"seek x drag")) return;
                if (!verify(native.drag(st,Math.round(st.width)-1,1) && player.position===0,"seek x reverse")) return;
                native.right(ss);
                if (!verify(player.position===1,"seek right key")) return;
                gs.enabledSlider = true; // Test FX/input only; bound owner stays disabled.
                gs.valueRequested.connect(value=>{ harness.volumeRequests++; gs.currentValue=value; });
                if (!verify(native.drag(gt,1,Math.round(gt.width)-1) && gs.currentValue===100 && volumeRequests===1,"gain x drag")) return;
                if (!verify(native.drag(gt,Math.round(gt.width)-1,1) && gs.currentValue===0 && volumeRequests===2,"gain x reverse")) return;
                native.right(gs);
                if (!verify(gs.currentValue===1 && volumeRequests===3 && gain.epoch==="" && gain.gain===-1,"gain key/no owner writes")) return;
                seek.width = 250; gain.width = 300;
                phase++;
            } else {
                if (!verify(st.width<250 && gt.width<200 && sth.rotation===0 && gh.rotation===0,"compact dimensions")) return;
                console.info("HIFI_HORIZONTAL_NATIVE_PASS"); Qt.quit();
            }
        }
    }
}