import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    ApolloHubW { id: shelf; screen: Quickshell.screens[0] }
    property var initialLayout: null
    Component.onCompleted: {
        shelf.menuOpen = true;
        shelf.editMode = true;
        h.initialLayout = JSON.stringify(shelf.layout);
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
        if (!ok) { console.error("APOLLO_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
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
            const frame = h.find(shelf.contentItem, "apolloHubManagedFrame");
            const chrome = frame ? h.find(frame, "managedWidgetChrome") : null;
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            switch (h.phase++) {
            case 0:
                if (!h.check(shelf.frameWidth === 1000 && shelf.frameHeight === 700, "standard defaults")) return;
                if (!h.check(pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                            Qt.MiddleButton, Qt.NoModifier, 0), "middle-click actual cube")) return;
                break;
            case 1: {
                const slider = h.find(chrome, "tesseractSizeSlider");
                if (!h.check(frame.managedManagementOpen && slider && slider.maximumValue === 100
                        && slider.enabledSlider && frame.tesseractResizeStops.length === 4, "shared slider")) return;
                h.dragTick(slider, 48);
                break;
            }
            case 2:
                if (shelf.sizeTick === 33 && ++h.dragAttempts < 4) { h.phase = 1; return; }
                if (frame.width !== shelf.frameWidth && ++h.layoutWait < 12) { h.phase--; return; }
                if (!h.check(shelf.sizeTick >= 46 && shelf.sizeTick <= 50
                        && shelf.frameWidth === Math.round(1000 + 200 * (shelf.sizeTick - 33) / 34)
                        && shelf.frameHeight === Math.round(700 + 150 * (shelf.sizeTick - 33) / 34)
                        && shelf.margins.left === Math.round((1280 - shelf.implicitWidth) / 2) && shelf.margins.top === 0
                        && shelf.editMode && JSON.stringify(shelf.layout) === h.initialLayout
                        && shelf.resizeLevel !== 3,
                        "off-notch " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight])) return;
                console.info("APOLLO_TESS_DRAG " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight]);
                chrome.stepSize(1);
                break;
            case 3:
                if (!h.check(shelf.sizeTick === 67 && shelf.frameWidth === 1200 && shelf.frameHeight === 850,
                        "expanded snap")) return;
                chrome.stepSize(1);
                break;
            case 4:
                if (!h.check(shelf.sizeTick === 100 && shelf.frameWidth === 1256 && shelf.frameHeight === 1067 && shelf.resizeLevel === 3
                        && !shelf.requestSizeTick(1000), "full clamp and invalid requests")) return;
                console.info("APOLLO_TESS_SNAP 67/1200x850 100/1256x1067");
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
