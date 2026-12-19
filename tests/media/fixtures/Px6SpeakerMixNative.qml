import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: root
    function find(o, name) {
        if (!o) return null;
        if (o.objectName === name) return o;
        for (const c of o.children || []) {
            const item = find(c, name);
            if (item) return item;
        }
        return null;
    }
    function check(condition, message) {
        if (!condition) throw Error(message);
    }
    FloatingWindow {
        implicitWidth: 390
        implicitHeight: 350
        MediaDeckPx6Channels {
            id: bank
            anchors.fill: parent
            monitoring: true
            hasRecorderChannel: true
        }
    }
    Timer {
        interval: 120
        repeat: true
        running: true
        property int phase: 0
        property int ticks: 0
        onTriggered: {
            try {
                if (++ticks >= 45) {
                    const bridge = root.find(bank, "mediaDeckPx6PrivateSpeakerMix");
                    throw Error("private mixer controls timed out " + JSON.stringify({
                        phase, requested: bridge.requested, manifest: Object.keys(bridge.manifest),
                        candidates: Object.keys(bridge.candidates), live: Object.keys(bridge.liveNodes),
                        sys: bridge.candidates.system?.properties,
                        sysStrip: root.find(bank, "mediaDeckPx6Channel_system")?.canToggleMute}));
                }
                const sys = root.find(bank, "mediaDeckPx6Channel_system");
                const lib = root.find(bank, "mediaDeckPx6Channel_library");
                const rec = root.find(bank, "mediaDeckPx6Channel_recorder");
                const mute = root.find(bank, "mediaDeckPx6Mute_system");
                const slider = root.find(bank, "mediaDeckPx6Fader_system");
                if (!sys?.canToggleMute || !lib?.canToggleMute || !rec?.canToggleMute) return;
                if (phase === 0) {
                    root.check(bank.mixing && sys.node !== bank.systemNode
                        && sys.node !== lib.node && sys.node !== rec.node
                        && sys.node.properties["node.name"] === "pa-patch-fixture-px6-sys-playback"
                        && slider.enabledSlider && mute.available, "physical SYS controls pin the private strip");
                    slider.valueRequested(38);
                    phase++;
                } else if (phase === 1 && Math.abs(sys.volume - 38) < 2) {
                    root.check(lib.volume > 95 && rec.volume > 95, "SYS fader did not lower REC or LIB");
                    mute.toggleRequested(mute.target, false);
                    phase++;
                } else if (phase === 2 && sys.muted) {
                    root.check(!lib.muted && !rec.muted, "SYS mute did not silence REC or LIB");
                    mute.toggleRequested(mute.target, true);
                    slider.valueRequested(100);
                    phase++;
                } else if (phase === 3 && !sys.muted && sys.volume > 95) {
                    console.info("PX6_SPEAKER_MIX_NATIVE_CONTROLS_PASS");
                    Qt.quit();
                }
            } catch (error) {
                console.error("PX6_SPEAKER_MIX_NATIVE_CONTROLS_FAIL", error);
                Qt.exit(1);
            }
        }
    }
}

