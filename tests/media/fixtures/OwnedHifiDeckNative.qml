// Stage as shell.qml only inside the hardware-free dedicated Hi-Fi fixture.
import QtQuick
import Quickshell
import "services/media"
import "widgets"

ShellRoot {
    property int phase: 0
    property int expectedGain: -1
    HeadlessMediaController {
        id: deck
        ownedHifiRoute: Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1"
    }
    FloatingWindow {
        visible: true
        implicitWidth: 420
        implicitHeight: 310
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
        repeat: true
        interval: 100
        onTriggered: {
            const scale = find(pane, "hifi-owned-volume-fader");
            if (phase === 0 && deck.ownedHifiRoute && !deck.busy) {
                if (!deck.loadMedia({source:"local-mpd",kind:"track",id:"fictional-silence.wav"})) return;
                phase++;
            } else if (phase === 1 && deck.loaded && !deck.busy) {
                if (!deck.transport("play")) return;
                phase++;
            } else if (phase === 2 && deck.ownsPlayback && deck.playbackState === "play"
                       && scale && scale.enabledSlider) {
                const before = scale.currentValue;
                expectedGain = before < 100 ? before + 1 : before - 1;
                scale.requestStepDelta(before < 100 ? 1 : -1);
                phase++;
            } else if (phase === 3 && scale && scale.enabledSlider
                       && scale.currentValue === expectedGain) {
                console.warn("OWNED_HIFI_DECK_PLAY_FADER_PASS current=" + scale.currentValue);
                Qt.quit();
            }
        }
    }
}
