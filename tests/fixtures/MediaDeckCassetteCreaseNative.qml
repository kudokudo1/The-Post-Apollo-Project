// Stage at checkout root; run in an isolated, hardware/audio-free Wayland session.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    MediaDeckW {
        id: deck
        menuOpen: true
        panelWidth: 520
        selectedOutput: Quickshell.screens[0]
    }
    TestCase { id: input; when: false }
    property var seam: null
    property bool baseline: false
    property int phase: 0
    property int attempts: 0
    property int clicks: 0
    property bool capturing: false
    Binding {
        target: witness.seam
        property: "height"
        value: 3
        when: witness.seam !== null && witness.baseline
        restoreMode: Binding.RestoreBindingOrValue
    }
    MouseArea {
        id: target
        width: 4; height: 3; z: -0.1
        onClicked: witness.clicks++
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok, message) {
        if (!ok) { console.error("HIFI_CREASE_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    Timer {
        interval: 500; repeat: true; running: true
        onTriggered: {
            if (witness.capturing) return;
            if (++witness.attempts > 32) { witness.check(false, "deadline"); return; }
            const frame = witness.find(deck.contentItem, "mediaDeckHousingFrame");
            const crease = witness.find(frame, "mediaDeckCassetteCrease");
            const cassette = witness.find(frame, "mediaDeckCassetteScreenPocket");
            const modeRow = witness.find(frame, "mediaDeckModeRow");
            if (!frame || !crease || !cassette || !modeRow || frame.width !== deck.panelWidth) return;
            witness.seam = crease;
            const p = crease.mapToItem(frame, 0, 0);
            const bottom = cassette.mapToItem(frame, 0, cassette.height).y;
            const controlsY = modeRow.mapToItem(frame, 0, 0).y;
            if (!witness.check(!crease.enabled && crease.visible && crease.height === (witness.baseline ? 3 : 4)
                    && crease.width === frame.width && p.x === 0 && p.y === bottom + 10
                    && controlsY > p.y + crease.height + 10, "span, top gap, exact height and control clearance")) return;
            target.parent = crease.parent;
            target.x = crease.width / 2;
            target.y = crease.y + 1;
            const calls = witness.clicks;
            input.mouseClick(target, 2, 1, Qt.LeftButton, Qt.NoModifier, 20);
            if (!witness.check(witness.clicks === calls + 1, "crease cannot consume pointer events")) return;
            witness.capturing = true;
            const suffix = deck.panelWidth + "-" + (witness.baseline ? "before" : "after");
            console.warn("HIFI_CREASE_BOX", suffix, p.x, p.y, crease.width, crease.height, bottom, controlsY);
            frame.grabToImage(result => {
                if (!witness.check(result.saveToFile("/test/" + suffix + ".png"), "render saved")) return;
                switch (witness.phase) {
                case 0: witness.baseline = true; break;
                case 1: witness.baseline = false; deck.panelWidth = 360; break;
                case 2: witness.baseline = true; break;
                case 3:
                    console.warn("HIFI_CREASE_NATIVE_PASS");
                    Qt.callLater(() => Qt.quit());
                    return;
                }
                ++witness.phase;
                witness.capturing = false;
            });
        }
    }
}
