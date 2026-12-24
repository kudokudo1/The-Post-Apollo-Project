// Stage at the checkout root. Run only under an isolated compositor/DBus
// with a synthetic home and disabled Hospital shell service transport.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    HospitalW {
        id: hospital
        screen: Quickshell.screens[0]
        menuOpen: Quickshell.env("HOSPITAL_TESSERACT_ISOLATED") === "1"
        keyboardActive: false
        workforceRosterVisible: false
    }
    property int phase: 0
    property int attempts: 0
    property int originalHeight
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
        if (!ok) { console.error("HOSPITAL_SIZE_FAIL", phase, message); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    Timer {
        interval: 150; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 70) { witness.check(false, "deadline"); return; }
            const cube = witness.find(hospital.contentItem, "managedHeaderCube");
            const menu = witness.find(hospital.contentItem, "tesseractMenu");
            const slider = witness.find(menu, "tesseractSizeSlider");
            if (!cube || (witness.phase > 0 && !menu) || hospital.height < 400
                    || hospital.width !== hospital.panelWidth + hospital.glowGutter * 2) return;
            const narrow = hospital.panelDisplayWidth < 1464;
            switch (witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(hospital.panelWidth === 744 && hospital.panelWidthTick === 0,
                        "legacy default width")) return;
                witness.originalHeight = hospital.height;
                input.mouseClick(cube, cube.width / 2, cube.height / 2, Qt.MiddleButton, Qt.NoModifier, 20);
                break;
            case 1: {
                if (!slider?.visible) return;
                if (!witness.check(menu.ownerResizeStops.length === (narrow ? 3 : 4)
                        && !hospital.requestHospitalWidthTick(-1)
                        && !hospital.requestHospitalWidthTick(101),
                        "useful legacy notches and invalid progress refusal")) return;
                if (!witness.check(slider.maximumValue === 100,
                        "Mounted slider sends the full shared progress domain")) return;
                slider.valueRequested(50);
                break;
            }
            case 2:
                if (!witness.check(hospital.panelWidthTick > 35 && hospital.panelWidthTick < 65
                        && hospital.panelWidth > 984 && hospital.panelWidth < 1224
                        && hospital.panelWidthLevel < 3 && hospital.height === witness.originalHeight,
                        "mounted slider intermediate width, unchanged height and sentinel")) return;
                hospital.requestHospitalWidthTick(99);
                break;
            case 3:
                if (!witness.check(hospital.panelWidthLevel === 2,
                        "99 must not claim the tray even on an output where width is clamped")) return;
                hospital.requestHospitalWidthTick(100);
                break;
            case 4:
                if (!witness.check(hospital.panelWidthLevel === 3
                        && hospital.panelWidth === Math.min(1464, hospital.panelDisplayWidth - 20)
                        && hospital.height === witness.originalHeight,
                        "exact full-width sentinel and display clamp")) return;
                hospital.menuOpen = false;
                if (!witness.check(!hospital.requestHospitalWidthTick(0)
                        && hospital.panelWidthTick === 100, "closed widget refuses requests")) return;
                console.warn("HOSPITAL_SIZE_NATIVE_PASS", hospital.panelDisplayWidth);
                Qt.callLater(() => Qt.quit());
                break;
            }
            ++witness.phase;
        }
    }
}
