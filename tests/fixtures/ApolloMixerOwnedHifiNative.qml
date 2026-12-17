// Stage at the checkout root before running this disposable fixture.
import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    property int phase: 0
    FloatingWindow {
        visible: true
        implicitWidth: 420
        implicitHeight: 320
        ApolloMixerVolumePane { id: pane; anchors.fill: parent; backend: null }
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    Timer {
        running: true
        interval: 100
        repeat: true
        onTriggered: {
            const deck = find(pane, "hifi-owned-volume-fader");
            if (phase === 0 && deck && deck.enabledSlider) {
                if (deck.currentValue !== 41) {
                    console.error("HIFI_MIXER_FAIL read"); Qt.quit(); return;
                }
                deck.requestStepDelta(1);
                phase++;
            } else if (phase === 1 && deck && deck.enabledSlider && deck.currentValue === 42) {
                console.warn("HIFI_MIXER_OWNED_GAIN_PASS");
                Qt.quit();
            }
        }
    }
}
