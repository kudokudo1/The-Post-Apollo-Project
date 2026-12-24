import QtQuick
import Quickshell
import "modules"

ShellRoot {
    id: harness
    property int phase: 0
    property int ticks: 0
    property bool sawKeyboardMapped: false
    property bool sawKeyboardPulse: false
    property string failure: ""
    Component.onCompleted: console.log("POWER_FOCUS_BOOT")
    PanelWindow {
        id: dock
        screen: Quickshell.screens[0]
        anchors { bottom: true; right: true }
        implicitWidth: 280
        implicitHeight: 65
        color: "#15151a"
    }
    Power {
        id: power
        screen: Quickshell.screens[0]
        dockHost: dock.contentItem
        onMappedKeyboardReadyChanged: if (mappedKeyboardReady) harness.sawKeyboardMapped = true
        onKeyboardFocusBoostChanged: if (keyboardFocusBoost) harness.sawKeyboardPulse = true
    }
    function check(ok,label) {
        if (!ok) {
            failure=label;
            console.error("POWER_FOCUS_FAIL "+label);
            Qt.callLater(() => Qt.exit(1));
        }
        return ok;
    }
    Timer {
        interval: 220
        running: true
        repeat: true
        onTriggered: {
            harness.ticks++;
            if (harness.ticks === 1 || harness.phase !== 7 || harness.ticks % 5 === 0)
                console.log("POWER_FOCUS_PHASE", harness.phase, "mapped", power.mappedKeyboardReady, "pending", power.keyboardFocusPending, "boost", power.keyboardFocusBoost);
            if (harness.ticks > 35) {
                harness.check(false, "timeout");
                return;
            }
            // Exercise the actual mounted Power menu repeatedly without
            // operating Lock, Logout, Reboot, or Shutdown.
            if (harness.phase < 6) {
                power.toggleMenu(false);
                if (!harness.check(!power.keyboardRequested && !power.keyboardFocusBoost
                                   && !power.keyboardFocusPending, "mouse non-grabbing")) return;
                harness.phase++;
            } else if (harness.phase === 6) {
                power.toggleMenu(true);
                if (!harness.check(power.keyboardRequested && power.menuOpen, "keyboard request")) return;
                harness.phase++;
            } else if (harness.phase === 7) {
                if (!harness.sawKeyboardMapped || !harness.sawKeyboardPulse || power.keyboardFocusBoost)
                    return;
                if (!harness.check(!power.keyboardFocusPending, "mapped acquisition completed")) return;
                power.toggleMenu(true);
                harness.phase++;
            } else {
                if (!harness.check(!power.menuOpen && !power.keyboardRequested
                                   && !power.keyboardFocusPending && !power.keyboardFocusBoost,
                                   "close releases focus")) return;
                console.log("POWER_FOCUS_PASS // mouse, mapped keyboard, release");
                Qt.callLater(() => Qt.exit(0));
            }
        }
    }
}
