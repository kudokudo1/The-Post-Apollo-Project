// Stage at the checkout root in a private Wayland/D-Bus session.
import QtQuick
import QtTest
import Quickshell
import qs.services.notifications
import "widgets/notifications"

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    NotificationsHubW {
        id: hub
        menuOpen: true
        screen: Quickshell.screens[0]
        widthSettingsPath: Quickshell.env("NOTIFY_SIZE_TEST_FILE")
    }
    property int phase: 0
    property int attempts: 0
    property int originalHeight: 0
    property int originalRows: 0
    function find(item,name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child,name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok,message) {
        if (!ok) { console.error("NOTIFY_TESSERACT_FAIL",phase,message); Qt.exit(1) }
        return ok;
    }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 95) { witness.check(false,"deadline"); return; }
            const frame=witness.find(hub.contentItem,"notificationsHubManagedFrame");
            const cube=witness.find(frame,"managedHeaderCube");
            const menu=witness.find(frame,"tesseractMenu");
            const slider=witness.find(menu,"tesseractSizeSlider");
            if (!cube || (witness.phase > 0 && !menu) || !hub.widthSettingsReady || hub.height<400 || hub.width!==hub.panelWidth) return;
            if (Quickshell.env("NOTIFY_SIZE_TEST_RESTORE")==="1") {
                if (witness.check(hub.width===600 && hub.widthTick===50,
                        "restored intermediate width, not snapped")) {
                    console.info("NOTIFY_TESSERACT_RESTORE_PASS");Qt.quit();
                }
                return;
            }
            switch(witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(hub.width===520 && hub.widthTick===33 && !hub.requestWidthTick(-1),
                        "baseline retained and invalid progress refused")) return;
                witness.originalHeight=hub.height;
                NotificationsService.push("Sizing fixture","Synthetic history row","Sizing fixture body");
                hub.searchQuery="Synthetic";
                input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 1:
                if (!slider?.visible || !hub.filteredRows.length) return;
                if (!witness.check(menu.open && menu.ownerResizeStops.map(item=>item.tick).join(",")==="0,33,67,100"
                        && slider.maximumValue===100, "existing cube mounts real incremental slider and four stops")) return;
                witness.originalRows=hub.filteredRows.length;
                slider.valueRequested(50);
                break;
            case 2:
                if (!witness.check(hub.widthTick===50 && hub.width===600 && hub.height===witness.originalHeight
                        && hub.filteredRows.length===witness.originalRows && hub.searchQuery==="Synthetic",
                        "intermediate width only; history/filter and vertical geometry preserved")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,120);
                break;
            case 3:
                if (!witness.check(hub.widthTick===67 && hub.width===680,"wheel advances to next notch")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,-120);
                break;
            case 4:
                if (!witness.check(hub.widthTick===33 && hub.width===520,"wheel returns to preceding notch")) return;
                hub.requestWindowWidth("max");
                hub.panelRightMargin=hub.screen.width-450;
                break;
            case 5:
                if (!witness.check(hub.widthTick===100 && hub.width===450 && hub.height===witness.originalHeight,
                        "clamps to safe screen width without changing chosen tick or height")) return;
                hub.panelRightMargin=5;
                hub.close();
                if (!witness.check(hub.visible && !hub.requestWidthTick(50),"closed stays mapped and rejects resize")) return;
                hub.menuOpen=true;
                hub.requestWidthTick(50);
                break;
            case 6:
                if (!witness.check(hub.width===600 && hub.searchQuery==="Synthetic" && hub.filteredRows.length===witness.originalRows,
                        "reopen keeps filter and history unchanged")) return;
                break;
            case 7:
                console.info("NOTIFY_TESSERACT_NATIVE_PASS"); Qt.quit(); return;
            }
            witness.phase++;
        }
    }
}
