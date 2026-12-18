import QtQuick
import QtTest
import Quickshell
import "widgets/weather"

ShellRoot {
    id: h
    property int phase: 0
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    WeatherStationW { id: shelf; screen: Quickshell.screens[0]; keyboardActive: false }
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
        if (!ok) { console.error("WEATHER_TESS_FAIL " + label); Qt.callLater(() => Qt.exit(1)); }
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
            const frame = h.find(shelf.contentItem, "weatherStationChrome");
            const chrome = frame ? h.find(frame, "managedWidgetChrome") : null;
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            switch (h.phase++) {
            case 0:
                if (!h.check(shelf.width === 1000 && shelf.height === 700 && shelf.margins.top === 9 && shelf.margins.right === 20, "compact defaults")) return;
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
                if (shelf.width !== shelf.frameWidth && ++h.layoutWait < 12) { h.phase--; return; }
                if (!h.check(shelf.sizeTick >= 46 && shelf.sizeTick <= 50
                        && shelf.width === Math.round(1200 + 300 * (shelf.sizeTick - 33) / 34)
                        && shelf.height === Math.round(850 + 180 * (shelf.sizeTick - 33) / 34)
                        && shelf.margins.right === 20 && shelf.margins.top === 9
                        && shelf.chassisLevel !== "fullscreen" && !shelf.terminalHoleActive,
                        "off-notch " + [shelf.sizeTick, shelf.width, shelf.height])) return;
                console.info("WEATHER_TESS_DRAG " + [shelf.sizeTick, shelf.width, shelf.height]);
                chrome.stepSize(1);
                break;
            case 3:
                if (!h.check(shelf.sizeTick === 67 && shelf.width === 1500 && shelf.height === 1030,
                        "expanded snap")) return;
                h.find(chrome,"tesseractSizeSlider").valueRequested(99);
                break;
            case 4:
                if (!h.check(shelf.sizeTick === 99 && shelf.width <= 1900 && shelf.height <= 1183
                        && shelf.margins.right === 20 && shelf.chassisLevel !== "fullscreen"
                        && !shelf.terminalHoleActive, "near Full uses normal reserve; terminal untouched")) return;
                chrome.stepSize(1);
                break;
            case 5:
                if (!h.check(shelf.sizeTick === 100 && shelf.width === 1920 && shelf.height === 1183
                        && shelf.margins.right === 0 && shelf.margins.top === 9
                        && shelf.chassisLevel === "fullscreen" && !shelf.requestSizeTick(1000),
                        "full exact owner contract only at 100")) return;
                console.info("WEATHER_TESS_SNAP 67/1500x1030 100/1920x1183");
                chrome.stepSize(-1);
                break;
            case 6:
                if (!h.check(shelf.sizeTick === 67 && shelf.margins.right === 20
                             && !shelf.terminalHoleActive, "normal right margin restored")) return;
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
