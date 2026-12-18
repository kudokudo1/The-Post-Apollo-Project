import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    ForestW {
        id: shelf
        screen: Quickshell.screens[0]
        fixtureOnly: true
        selectedTreeIndex: 2
        dockCenterX: 960
        gitFullscreenReference: ({
            screen: {width: 1650}, glowGutter:14,
            visualBottomY:1110, panelTopMargin:0, topGlowGutter:9
        })
    }
    Component.onCompleted: shelf.menuOpen = true
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("FOREST_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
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
            const frame = h.find(shelf.contentItem, "forestWorkspaceFrame");
            const chrome = frame ? h.find(frame, "managedWidgetChrome") : null;
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            switch (h.phase++) {
            case 0:
                if (!h.check(shelf.frameWidth === 930 && shelf.frameHeight === 610
                            && shelf.width === 954 && shelf.height === 627
                            && shelf.margins.top === 0 && shelf.margins.left === 483
                            && !shelf.localViewWanted && !shelf.fixtureDemoActionAvailable,
                            "compact, top/dock anchor and no provider request")) return;
                shelf.forestPromptInput.text = "SYNTHETIC UNSENT DRAFT";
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
                if (shelf.sizeTick === 0 && ++h.dragAttempts < 4) { h.phase = 1; return; }
                if (frame.height !== shelf.frameHeight && ++h.layoutWait < 12) { h.phase--; return; }
                if (!h.check(shelf.sizeTick >= 46 && shelf.sizeTick <= 50
                        && shelf.frameWidth === 930
                        && shelf.frameHeight === Math.round(790 + 311 * (shelf.sizeTick - 33) / 34)
                        && shelf.margins.left === 483 && shelf.margins.top === 0
                        && shelf.forestPromptInput.text === "SYNTHETIC UNSENT DRAFT" && shelf.selectedTreeIndex === 2
                        && !shelf.modelPopupOpen && !shelf.localViewWanted && !shelf.fixtureDemoActionAvailable,
                        "off-notch " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight])) return;
                console.info("FOREST_TESS_DRAG " + [shelf.sizeTick, shelf.frameWidth, shelf.frameHeight]);
                chrome.stepSize(1);
                break;
            case 3:
                if (!h.check(shelf.sizeTick === 67 && shelf.frameWidth === 930 && shelf.frameHeight === 1101,
                        "Full Height keeps width and uses Git cap")) return;
                h.find(chrome, "tesseractSizeSlider").valueRequested(99);
                break;
            case 4:
                if (!h.check(shelf.sizeTick === 99 && shelf.frameWidth < 1622
                        && shelf.frameHeight === 1101 && shelf.chassisLevel !== 3,
                        "near Full Width still not in shell Full Width state")) return;
                chrome.stepSize(1);
                break;
            case 5:
                if (!h.check(shelf.sizeTick === 100 && shelf.frameWidth === 1622
                       && shelf.frameHeight === 1101 && shelf.chassisLevel === 3
                       && shelf.margins.left === 137 && shelf.margins.top === 0
                       && !shelf.requestSizeTick(101) && shelf.selectedTreeIndex === 2
                       && !shelf.localViewWanted && !shelf.fixtureDemoActionAvailable,
                        "Full Width cap and exact shell sentinel")) return;
                console.info("FOREST_TESS_SNAP 67/930x1101 100/1622x1101");
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
