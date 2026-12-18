import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    readonly property bool restore: Quickshell.env("PA_TESS_PHASE") === "restore"
    readonly property int restoredTick: Number(Quickshell.env("PA_TESS_RESTORED_TICK") || -1)
    readonly property bool bounded: Quickshell.env("PA_TESS_PHASE") === "bounded"
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    MediaDeckW {
        id: deck
        resizePreferencesEnabled: !h.bounded
        transportMode: "mpris"
        panelLeftMargin: 24
    }
    Component.onCompleted: deck.menuOpen = true
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("HIFI_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    property int ticks: 0
    property int layoutWait: 0
    property int dragAttempts: 0
    function dragTick(slider, goal) {
        const thumb = h.find(slider, "selectorHardwareThumb");
        if (!h.check(thumb && thumb.width && slider.handleTravel() > 0, "painted slider thumb")) return;
        const p = thumb.mapToItem(slider, thumb.width / 2, thumb.height / 2);
        const dest = p.y + slider.handleYForValue(goal)
            - slider.handleYForValue(slider.currentValue);
        keys.mousePress(slider, p.x, p.y);
        keys.mouseMove(slider, p.x, dest, 20, Qt.LeftButton);
        keys.mouseRelease(slider, p.x, dest);
    }
    Timer {
        interval: 400
        running: true
        repeat: true
        onTriggered: {
            if (++ticks > 50) { h.check(false, "timed out"); return; }
            const frame = h.find(deck.contentItem, "mediaDeckHousingFrame");
            if (!frame || !deck.visible) return;
            const chrome = h.find(frame, "managedWidgetChrome");
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            if (h.restore) {
                if (deck.sizeTick !== h.restoredTick) return;
                if (!h.check(frame.width === Math.round(440 + 80 * (h.restoredTick - 33) / 34)
                            && deck.panelHeight === 854, "restored interpolated width and unchanged height")) return;
                console.info("HIFI_TESS_RESTORED " + deck.sizeTick + "/" + frame.width);
                Qt.exit(0);
                return;
            }
            switch (h.phase++) {
            case 0:
                if (!h.check(frame.width === Math.min(h.bounded ? 464 : 520, deck.maximumPanelWidth)
                            && deck.panelHeight === 854 && !frame.managedManagementOpen, "natural width")) return;
                if (!h.check(pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                            Qt.MiddleButton, Qt.NoModifier, 0), "middle-click actual header cube")) return;
                break;
            case 1: {
                const slider = h.find(chrome, "tesseractSizeSlider");
                if (!h.check(frame.managedManagementOpen && slider && slider.maximumValue === 100
                        && slider.enabledSlider && frame.tesseractResizeStops.length === 4, "shared Mixer-style slider")) return;
                if (h.bounded)
                    keys.mouseWheel(cube, cube.width / 2, cube.height / 2, 0, -120);
                else
                    h.dragTick(slider, 48);
                break;
            }
            case 2:
                if (!h.bounded) {
                    if (deck.sizeTick === 67 && ++h.dragAttempts < 4) { h.phase = 1; return; }
                    const width = Math.round(440 + 80 * (deck.sizeTick - 33) / 34);
                    if (frame.width !== width && ++h.layoutWait <= 10) { h.phase--; return; }
                    if (!h.check(deck.sizeTick >= 46 && deck.sizeTick <= 50 && frame.width === width
                        && !deck.requestSizeTick(-1) && !deck.requestSizeTick(101)
                        && !deck.requestSizeTick(0.5), "off-notch " + [deck.sizeTick, frame.width])) return;
                    console.info("HIFI_TESS_RESIZE " + deck.sizeTick + "/" + frame.width);
                    h.phase = 9;
                    return;
                }
                if (!h.check(frame.width === 440 && deck.sizeTick === 33, "wheel snaps to 33 from 67")) return;
                chrome.stepSize(-1);
                break;
            case 3:
                if (!h.check(frame.width === 360 && deck.sizeTick === 0, "wheel snaps to compact")) return;
                chrome.stepSize(1);
                break;
            case 4:
                if (!h.check(deck.sizeTick === 33, "wheel snaps to medium")) return;
                chrome.stepSize(1);
                break;
            case 5:
                if (!h.check(deck.sizeTick === 67, "wheel snaps to standard")) return;
                chrome.stepSize(1);
                break;
            case 6:
                if (!h.check(frame.width === 464 && deck.sizeTick === 100
                        && deck.chassisLeft + frame.width <= deck.shadowOutputWidth - 8,
                        "large clamps to output " + [frame.width, deck.sizeTick, deck.chassisLeft, deck.shadowOutputWidth])) return;
                console.info("HIFI_TESS_RESIZE bounded/" + frame.width);
                Qt.callLater(() => Qt.exit(0));
                break;
            case 11:
                Qt.callLater(() => Qt.exit(0));
                break;

            }
        }
    }
}
