// Stage at the checkout root and run only in a private Wayland/D-Bus session
// with disposable stores. Never supply a production Tasks or Notes directory.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    TasksW {
        id: panel
        menuOpen: Quickshell.env("TASKS_TESSERACT_ISOLATED") === "1"
        screen: Quickshell.screens[0]
        dockCenterX: screen ? screen.width * 0.72 : 700
        chassisTopY: 20
        selectedMainModeIndex: 2  // Synthetic, disconnected Projects view.
    }
    property int phase: 0
    property int attempts: 0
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
        if (!ok) { console.error("TASKS_TESSERACT_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    function expected(width, height) {
        const h = Math.min(height, panel.screen.height - 21);
        return {width: Math.min(width, panel.screen.width - 24, Math.floor(h * 0.58)), height: h};
    }
    function matches(width, height) {
        return panel.frameWidth === width && panel.frameHeight === height
            && panel.margins.left === Math.max(0, Math.min(panel.screen.width - panel.implicitWidth,
               Math.round(panel.dockCenterX - panel.implicitWidth / 2)))
            && panel.margins.top === Math.max(0, Math.min(panel.screen.height - panel.implicitHeight, 8))
            && panel.activeMode.id === "projects";
    }
    Timer {
        interval: 150; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 80) { witness.check(false, "deadline"); return; }
            const cube = witness.find(panel.contentItem, "managedHeaderCube");
            const menu = witness.find(panel.contentItem, "tesseractMenu");
            const slider = witness.find(menu, "tesseractSizeSlider");
            if (!cube || (witness.phase > 0 && !menu) || !panel.screen || panel.height !== panel.implicitHeight
                    || panel.width !== panel.implicitWidth) return;
            switch (witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(witness.matches(432,790) && panel.resizeTick === 0
                        && !panel.requestChassisTick(101) && !panel.requestChassisLevel("invalid"),
                        "preserved compact size, anchor, and invalid/unknown requests refused")) return;
                input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 1:
                if (!slider?.visible || !menu.dimensionEnabled || !menu.open) return;
                if (!witness.check(slider.maximumValue === 100
                        && menu.ownerResizeStops.map(stop=>stop.tick).join(",")==="0,33,67,100",
                        "mounted 0–100 Tesseract uses four notches")) return;
                slider.valueRequested(50);
                break;
            case 2: {
                const a = witness.expected(560,1020), b = witness.expected(660,1180);
                if (!witness.check(panel.resizeTick === 50 && panel.editorHeightLimit === 520
                        && witness.matches(Math.round((a.width+b.width)/2), Math.round((a.height+b.height)/2)),
                        "intermediate view, editor budget and dock anchor preserved")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,120);
                break;
            }
            case 3: {
                const tall = witness.expected(660,1180);
                if (!witness.check(panel.resizeTick === 67 && witness.matches(tall.width,tall.height),
                        "wheel advances to Tall notch and respects width-height clamp")) return;
                panel.requestChassisLevel("large");
                break;
            }
            case 4: {
                const large = witness.expected(760,1345);
                if (!witness.check(panel.resizeTick === 100 && witness.matches(large.width,large.height),
                        "old large width and height, clamped on short output")) return;
                panel.menuOpen = false;
                if (!witness.check(panel.visible && !panel.requestChassisTick(0)
                        && panel.resizeTick === 100 && panel.activeMode.id === "projects",
                        "closed size requests refused, panel stays mapped and view unchanged")) return;
                console.warn("TASKS_TESSERACT_NATIVE_PASS", panel.screen.height);
                Qt.callLater(() => Qt.quit());
                break;
            }
            }
            ++witness.phase;
        }
    }
}
