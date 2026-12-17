// Mount from the checkout root in a disposable Wayland session.
import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: harness
    property int phase: 0
    property bool isolatedWriteFixture: Quickshell.env("POST_APOLLO_HIFI_GAIN_TEST") === "1"
    property bool expectOwner: Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1"
    MediaDeckW { id: deck; menuOpen: true }
    function named(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const candidate = named(child, name);
            if (candidate) return candidate;
        }
        return null;
    }
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            const gain = harness.named(deck.contentItem, "mediaDeckOwnedGain");
            const scale = harness.named(gain, "hifi-owned-volume-fader");
            if (!gain || !scale || !deck.visible) return;
            if (phase === 0) {
                if (!gain.visible || !scale.horizontalStep ||
                    gain.y + gain.height + 10 > gain.parent.height ||
                    scale.width < 100 || gain.observesOwner !== expectOwner)
                    throw Error("FAIL Hi-Fi gain layout or route guard");
                if (!expectOwner) {
                    if (scale.enabledSlider || gain.gain !== -1)
                        throw Error("FAIL shared route exposes a gain");
                    deck.transportMode = "mpris";
                    phase = 3;
                } else if (scale.enabledSlider) {
                    if (!isolatedWriteFixture) throw Error("Do not write outside the explicit disposable fixture");
                    if (scale.currentValue !== 41) throw Error("FAIL opening changed gain");
                    scale.requestStepDelta(1);
                    phase = 1;
                }
            } else if (phase === 1 && scale.enabledSlider && scale.currentValue === 42) {
                deck.transportMode = "mpris";
                phase = 2;
            } else if (phase >= 2) {
                if (gain.visible || scale.enabledSlider || gain.gain !== -1)
                    throw Error("FAIL mode switch held owned gain");
                console.info(expectOwner ? "HIFI_DECK_OWNED_FADER_PASS" : "HIFI_DECK_UNAVAILABLE_FADER_PASS");
                Qt.quit();
            }
        }
    }
}
