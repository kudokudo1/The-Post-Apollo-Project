import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property bool checkedDynamicHeading: false
    readonly property bool git: Quickshell.env("PA_TESS_FIXTURE") === "git"
    property var owner: null
    property int phase: 0
    property int ticks: 0
    property int dragAttempts: 0
    property int layoutWait: 0
    TestEvent { id: pointer }
    TestCase { id: mouse; when: false }
    Component { id: cpuOwner; CpuPlusW { screen: Quickshell.screens[0]; systemTelemetry: null; fanControl: null } }
    Component { id: gitOwner; GitW { screen: Quickshell.screens[0] } }
    Component.onCompleted: {
        owner = (git ? gitOwner : cpuOwner).createObject(h);
        owner.menuOpen = true;
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const result = find(child, name);
            if (result) return result;
        }
        return null;
    }
    function require(ok, message) {
        if (!ok) { console.error("CPU_GIT_TESS_FAIL " + message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    function dragTo(slider, goal) {
        const thumb = find(slider, "selectorHardwareThumb");
        if (!require(thumb && thumb.width && slider.handleTravel() > 0, "slider thumb")) return;
        const p = thumb.mapToItem(slider, thumb.width / 2, thumb.height / 2);
        const dest = p.y + slider.handleYForValue(goal) - slider.handleYForValue(slider.currentValue);
        mouse.mousePress(slider, p.x, p.y);
        mouse.mouseMove(slider, p.x, dest, 20, Qt.LeftButton);
        mouse.mouseRelease(slider, p.x, dest);
    }
    function dimensions() {
        return git ? [owner.panelWidth, owner.panelHeight, owner.effectivePanelLeftMargin]
            : [owner.width, owner.height, owner.chassisRightMargin];
    }
    Timer {
        interval: 400
        running: true
        repeat: true
        onTriggered: {
            if (++h.ticks > 50) { h.require(false, "timeout"); return; }
            if (!owner || !owner.visible || (h.git && !owner.firstOpenControlsFrame)) return;
            const frame = h.find(owner.contentItem, h.git ? "gitChromeFrame" : "cpuChrome");
            const chrome = h.find(frame, "managedWidgetChrome");
            const cube = h.find(chrome, "managedHeaderCube");
            if (!cube || !cube.visible || !cube.width) return;
            if (!h.git && !h.require(owner.displayName === "APOLLO CONSOLE"
                        && frame.widgetName === owner.displayName
                        && frame.widgetHeading === owner.displayName + " // " + owner.currentModeDisplayName
                        && chrome.heading === frame.widgetHeading, "actual canonical Apollo Console heading through managed chassis")) return;
            if(!h.git && h.phase===0 && !h.checkedDynamicHeading) {
                const priorMode=owner.selectedModeIndex, priorSetting=owner.settingsSubMode, priorSystem=owner.systemSubMode;
                owner.settingsSubMode="MOUSE";owner.selectedModeIndex=6;
                if(!h.require(frame.widgetHeading==="APOLLO CONSOLE // MOUSE" && chrome.heading===frame.widgetHeading,"selected Mouse header"))return;
                owner.systemSubMode="MEMORY";owner.selectedModeIndex=3;
                if(!h.require(frame.widgetHeading==="APOLLO CONSOLE // MEMORY" && chrome.heading===frame.widgetHeading,"selected Memory header"))return;
                owner.settingsSubMode=priorSetting;owner.systemSubMode=priorSystem;owner.selectedModeIndex=priorMode;
                h.checkedDynamicHeading=true;return;
            }
            const a = h.dimensions();
            const beforeWidth = h.git ? 1120 : 1000, beforeHeight = h.git ? 790 : 834;
            const biggerWidth = h.git ? 1360 : 1180, biggerHeight = h.git ? 920 : 980;
            const margin = h.git ? 600 : 220;
            switch (h.phase++) {
            case 0:
                if (!h.require(owner.sizeTick === 33 && a[0] === beforeWidth
                               && a[1] === beforeHeight && a[2] === margin,
                               "existing size and margin " + a)) return;
                if (!h.require(pointer.mouseClick(cube, cube.width / 2, cube.height / 2,
                               Qt.MiddleButton, Qt.NoModifier, 0), "middle-click cube")) return;
                break;
            case 1: {
                const slider = h.find(chrome, "tesseractSizeSlider");
                if (!h.require(frame.managedManagementOpen && slider && slider.enabledSlider
                               && slider.maximumValue === 100 && frame.tesseractResizeStops.length === 4,
                               "shared size slider")) return;
                h.dragTo(slider, 48);
                break;
            }
            case 2: {
                if (owner.sizeTick === 33 && ++h.dragAttempts < 4) { h.phase = 1; return; }
                const f = (owner.sizeTick - 33) / 34;
                const w = Math.round(beforeWidth + (Math.min(biggerWidth, owner.normalWidthBudget) - beforeWidth) * f);
                const ht = Math.round(beforeHeight + (biggerHeight - beforeHeight) * f);
                if (a[0] !== w && ++h.layoutWait < 10) { h.phase--; return; }
                if (!h.require(owner.sizeTick >= 46 && owner.sizeTick <= 50 && a[0] === w && a[1] === ht
                               && a[2] === margin && owner.resizeLevel !== 3,
                               "continuous actual geometry " + [owner.sizeTick, a])) return;
                console.info("CPU_GIT_TESS_DRAG " + [h.git ? "git" : "cpu", owner.sizeTick, a]);
                chrome.stepSize(1);
                break;
            }
            case 3:
                if (!h.require(owner.sizeTick === 67 && a[0] === Math.min(biggerWidth, owner.normalWidthBudget)
                               && a[1] === biggerHeight && a[2] === margin, "large exact snap " + a)) return;
                h.find(chrome, "tesseractSizeSlider").valueRequested(99);
                break;
            case 4:
                if (!h.require(owner.sizeTick === 99 && owner.resizeLevel !== 3 && a[2] === margin
                        && a[0] <= owner.normalWidthBudget && a[1] <= owner.heightBudget,
                        "99 clamps in regular pose " + a)) return;
                chrome.stepSize(1);
                break;
            case 5:
                if (!h.require(owner.sizeTick === 100 && owner.resizeLevel === 3
                               && a[0] === (h.git ? 1892 : 1918) && a[1] === (h.git ? 1178 : 1200)
                               && a[2] === (h.git ? 14 : 1) && !owner.requestSizeTick(101),
                               "native full margin, viewport, sentinel " + a)) return;
                console.info("CPU_GIT_TESS_FULL " + [h.git ? "git" : "cpu", a]);
                chrome.stepSize(-1);
                break;
            case 6:
                if (!h.require(owner.sizeTick === 67 && owner.resizeLevel !== 3 && a[2] === margin,
                               "release full restores original reservation")) return;
                Qt.callLater(() => Qt.exit(0));
                break;
            }
        }
    }
}
