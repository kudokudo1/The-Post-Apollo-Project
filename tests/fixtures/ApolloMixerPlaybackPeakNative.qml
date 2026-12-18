import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    FloatingWindow {
        implicitWidth: 710
        implicitHeight: 300
        visible: true
        ApolloMixerVolumePane {
            id: pane
            anchors.fill: parent
        }
    }
    function bars(item) {
        const found = [];
        if (item.objectName === "playback-peak-meter" && item.visible)
            found.push(item);
        for (const child of (item.children || []))
            found.push(...bars(child));
        return found;
    }
    property int tick: 0
    property bool hidden: false
    property int hiddenAt: 0
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            ++tick;
            if (tick > 90) {
                console.error("PEAK_FIXTURE_FAIL " + JSON.stringify(bars(pane).map(b => b.currentPeak)));
                Qt.exit(1);
                return;
            }
            if (hidden) {
                if (bars(pane).length !== 0 || pane.connected) {
                    console.error("PEAK_FIXTURE_HIDDEN_WRONG_STATE");
                    Qt.exit(1);
                }
                if (tick === hiddenAt + 1)
                    console.info("PEAK_FIXTURE_HIDE");
                if (tick >= hiddenAt + 25)
                    Qt.exit(0);
                return;
            }
            const peak = bars(pane).map(b => b.currentPeak).sort((a,b) => a-b);
            if (peak.length === 2 && peak[0] > 0.025 && peak[0] < 0.125
                    && peak[1] > 0.35 && peak[1] < 0.70) {
                console.info("PEAK_FIXTURE_ISOLATION " + JSON.stringify(peak));
                hidden = true;
                hiddenAt = tick;
                pane.monitoring = false;
                pane.visible = false;
            }
        }
    }
}
