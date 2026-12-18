import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    FinanceW {
        id: shelf
        screen: Quickshell.screens[0]
        keyboardActive: false
        chassisTopY: 100
        dockCenterX: 960
    }
    property string initialMode: ""
    Component.onCompleted: {
        initialMode = shelf.selectedMainMode;
        shelf.menuOpen = true;
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("FINANCE_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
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
            if (++ticks > 40) { h.check(false, "timed out"); return; }
            const frame = h.find(shelf.contentItem, "financeManagedFrame");
            const chrome = frame ? h.find(frame, "managedWidgetChrome") : null;
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            switch (h.phase++) {
            case 0:
                if (!h.check(shelf.frameWidth === 432 && shelf.frameHeight === 790 && shelf.margins.top === 91 && shelf.margins.left === 732, "compact defaults")) return;
                if (!h.check(pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                            Qt.MiddleButton, Qt.NoModifier, 0), "middle-click actual cube")) return;
                break;
            case 1: {
                const slider = h.find(chrome, "tesseractSizeSlider");
                if (!h.check(frame.managedManagementOpen && slider && slider.maximumValue === 100
                        && slider.enabledSlider && frame.tesseractResizeStops.length === 5, "shared slider")) return;
                h.dragTick(slider, 38);
                break;
            }
            case 2:
                if (shelf.sizeTick === 0 && ++h.dragAttempts < 4) { h.phase = 1; return; }
                if (frame.height !== shelf.frameHeight && ++h.layoutWait < 12) { h.phase--; return; }
                if (!h.check(shelf.sizeTick >= 36 && shelf.sizeTick <= 40
                        && shelf.frameWidth === 1000
                        && shelf.frameHeight === Math.round(790 + 230 * (shelf.sizeTick - 25) / 25)
                        && shelf.margins.left === 448 && shelf.margins.top === 91
                        && shelf.chassisLevel === "expanded" && shelf.selectedMainMode === h.initialMode,
                        "off-notch " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight])) return;
                console.info("FINANCE_TESS_DRAG " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight]);
                chrome.stepSize(1);
                break;
            case 3:
                if (!h.check(shelf.sizeTick === 50 && shelf.frameWidth === 1000 && shelf.frameHeight === 1020,
                        "exact third legacy Tall")) return;
                chrome.stepSize(1);
                break;
            case 4:
                if (!h.check(shelf.sizeTick === 75 && shelf.frameWidth === 1000 && shelf.frameHeight === 1345,
                        "exact fourth legacy Large")) return;
                h.find(chrome,"tesseractSizeSlider").valueRequested(99);
                break;
            case 5:
                if (!h.check(shelf.sizeTick === 99 && shelf.frameWidth < 1896 && shelf.frameHeight === 1345
                        && shelf.margins.left > 0 && shelf.chassisLevel === "large",
                        "near Full retains ordinary anchor and exact sentinel")) return;
                chrome.stepSize(1);
                break;
            case 6:
                if (!h.check(shelf.sizeTick === 100 && shelf.frameWidth === 1896 && shelf.frameHeight === 1345
                        && shelf.margins.left === 0 && shelf.margins.top === 0
                        && shelf.chassisLevel === "fullscreen" && !shelf.requestSizeTick(1000)
                        && shelf.selectedMainMode === h.initialMode,
                        "full exact owner contract only at 100")) return;
                console.info("FINANCE_TESS_SNAP 50/1000x1020 75/1000x1345 100/1896x1345");
                chrome.stepSize(-1);
                break;
            case 7:
                if (!h.check(shelf.sizeTick === 75 && shelf.margins.left === 448 && shelf.margins.top === 91,
                        "ordinary anchored placement restored")) return;
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
