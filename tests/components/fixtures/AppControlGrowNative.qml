// Disposable App Control surface only: no telemetry, tasks, applications or terminal.
import QtQuick
import Quickshell
import "components" as Shared

ShellRoot {
    id: harness
    readonly property bool smallOutput: Quickshell.env("APP_CONTROL_RESIZE_SMALL")==="1"
    property int step: 0
    property bool confirmationHeld: false
    property int selectedMode: 2
    property int actionCalls: 0
    function check(ok, message) {
        if (!ok) { console.error("APP_CONTROL_RESIZE_FAIL", message); Qt.exit(1); }
        return ok
    }
    Shared.AppControlPanel {
        id: preview
        screen: Quickshell.screens[0]
        visible: true
        chassisSizeTick: workbench.chassisSizeTick
    }
    Shared.AppControlPanel {
        id: workbench
        screen: Quickshell.screens[0]
        visible: true
        chassisResizeLocked: harness.confirmationHeld
        Shared.WindowPanelFrame {
            id: chrome
            anchors.fill: parent
            anchors.margins: workbench.chassisInset
            managed: true
            widgetName: "App Control geometry fixture"
            currentSize: "fixed"
            sizeOptions: [{id:"fixed",label:"STANDARD"}]
            tesseractResizeParent: workbench.chassisCanGrow && !workbench.chassisResizeLocked
            tesseractResizeProgress: workbench.chassisSizeTick
            tesseractResizeStops: workbench.chassisResizeStops
            onManagedResizeProgressRequested: tick => workbench.requestChassisSizeTick(tick)
            Rectangle {
                id: rail
                width: 110
                anchors { top: parent.top; bottom: parent.bottom; left: parent.left; topMargin: 68; bottomMargin: 12; leftMargin: 12 }
            }
            Rectangle {
                id: results
                width: 310
                anchors { top: rail.top; bottom: rail.bottom; left: rail.right }
            }
            Rectangle {
                id: detail
                anchors { top: rail.top; bottom: rail.bottom; left: results.right; right: parent.right; rightMargin: 12 }
            }
            MouseArea {
                anchors.fill: parent
                visible: harness.confirmationHeld
                z: 9000
                onClicked: mouse => { mouse.accepted=true }
            }
        }
    }
    Timer {
        interval: 120; running: true; repeat: true
        onTriggered: {
            if (!preview.width || !workbench.width || !workbench.screen) return
            if (!harness.check(preview.width===workbench.width && preview.height===workbench.height,
                               "preview and live host stay identical")) return
            if (!harness.check(workbench.margins.top===-3 && workbench.margins.left===2
                               && rail.width===110 && results.width===310 && (harness.smallOutput || detail.width>=366)
                               && rail.y===68 && harness.selectedMode===2 && harness.actionCalls===0,
                               "anchoring, fixed columns and action state stayed unchanged")) return
            if (harness.step===0) {
                if (!harness.check(workbench.implicitWidth===834 && workbench.implicitHeight===730,
                                   "original dimensions")) return
                if (harness.smallOutput) {
                    if (!harness.check(!workbench.chassisCanGrow && !chrome.tesseractResizeParent
                                       && !workbench.requestChassisSizeTick(100),
                                       "no resize option when original viewport cannot fit")) return
                    console.info("APP_CONTROL_GROW_SMALL_NATIVE_PASS",workbench.width,workbench.height)
                    Qt.quit(); return
                }
                if (!harness.check(workbench.chassisCanGrow && chrome.tesseractResizeParent
                                   && chrome.tesseractResizeStops.map(s=>s.tick).join(",")==="0,33,67,100",
                                   "four measured stops through shared chrome")) return
                chrome.managedResizeProgressRequested(49)
            } else if (harness.step===1) {
                if (!harness.check(workbench.chassisSizeTick===49 && workbench.width>834
                                   && workbench.width<1200 && workbench.height>730
                                   && workbench.height<920,
                                   "continuous position between snap stops")) return
                harness.confirmationHeld=true
                chrome.managedResizeProgressRequested(100)
            } else if (harness.step===2) {
                if (!harness.check(!chrome.tesseractResizeParent && workbench.chassisSizeTick===49
                                   && !workbench.requestChassisSizeTick(100),
                                   "confirmation rejects resize")) return
                harness.confirmationHeld=false
                chrome.managedResizeProgressRequested(100)
            } else {
                if (!harness.check(workbench.width===1200 && workbench.height===920
                                   && !workbench.requestChassisSizeTick(101),
                                   "bounded max and invalid input rejected")) return
                console.info("APP_CONTROL_GROW_NATIVE_PASS",workbench.width,workbench.height,detail.width)
                Qt.quit(); return
            }
            harness.step++
        }
    }
    Timer { interval: 9000; running: true; onTriggered: harness.check(false,"timeout") }
}
