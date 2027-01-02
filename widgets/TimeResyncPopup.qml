import QtQuick
import qs.services.time
import "../components"

// Clock's top static C10 resync options menu. This is presentation only: the existing shared
// TimeSettings service owns confirmation, authorization, diagnostics and
// reference checks. Merely opening this menu never changes Linux time.
WindowPanelFrame {
    id: popup
    property bool textHashGlowActive: false

    signal closeRequested()

    width: 308
    height: 320
    radius: 0
    // Original RESYNC yellow identity: its own border and two-stage halo.
    // Keep the dark opaque background and top-right control anchoring.
    // The popup is presentation-only; no TimeSettings behavior changes.
    fillColor: Colors.black
    fillOpacity: 1.0
    borderColor: Colors.yellow
    borderWidth: 1
    glowVisible: true
    glowColor: Colors.yellow
    closeGlowSpread: 6
    closeGlowOpacity: 0.46
    wideGlowSpread: 13
    wideGlowOpacity: 0.18
    clipContent: true

    Column {
        anchors.fill: parent
        anchors.margins: 9
        spacing: 6

        Row {
            width: parent.width
            height: 24
            spacing: 6

            TimeHashText {
                glowActive: popup.textHashGlowActive
                width: Math.max(0, parent.width - closePopup.width - parent.spacing)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "TIME // RESYNC"
                color: Colors.yellow
                font.pixelSize: 12
            }
            CrossCloseButton {
                id: closePopup
                // Compact popup header retains its 25px-wide control.
                width: 25
                Accessible.name: "Close Time resync popup"
                onCloseRequested: popup.closeRequested()
            }
        }

        TimeHashText {
            glowActive: popup.textHashGlowActive
            width: parent.width
            height: 30
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            color: Colors.white
            text: "ONE-SHOT HOST TIME CORRECTION // EXPLICIT CONFIRM AND POLKIT AUTHORIZATION REQUIRED"
        }

        Row {
            width: parent.width
            height: 33
            spacing: 6

            TimeActionButton {
                id: confirmResync
                width: (parent.width - parent.spacing) / 2
                height: parent.height
                actionRole: "sync"
                label: "CONFIRM RESYNC"
                labelPixelSize: 10
                available: TimeSettings.resyncConfirmRequired
                           && !TimeSettings.resyncAuthPending
                           && !TimeSettings.authSessionActive
                           && TimeSettings.resyncStatus !== "working"
                onLeftClicked: TimeSettings.requestResync()
            }
            CancelButton { keyboardActivationSignal:"leftClicked";
                id: cancelResync
                width: (parent.width - parent.spacing) / 2
                height: parent.height

                label: "CANCEL"
                labelPixelSize: 10
                available: TimeSettings.resyncConfirmRequired
                onLeftClicked: {
                    TimeSettings.cancelResync();
                    popup.closeRequested();
                }
            }
        }

        Row {
            width: parent.width
            height: 33
            spacing: 6

            TimeActionButton {
                id: diagnoseResync
                width: (parent.width - parent.spacing) / 2
                height: parent.height
                actionRole: "sync"
                label: "DIAGNOSE"
                labelPixelSize: 10
                available: !TimeSettings.diagnosticBusy
                onLeftClicked: TimeSettings.diagnoseResync()
            }
            TimeActionButton {
                id: checkTime
                width: (parent.width - parent.spacing) / 2
                height: parent.height
                actionRole: "sync"
                label: "CHECK TIME"
                labelPixelSize: 10
                available: !TimeSettings.referenceChecking
                           && !TimeSettings.authSessionActive
                onLeftClicked: TimeSettings.checkTimeAccuracy()
            }
        }

        TimeHashText {
            glowActive: popup.textHashGlowActive
            width: parent.width
            height: 37
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            color: Colors.yellow
            text: "RESULT // " + TimeSettings.resyncMessage
        }

        TimeHashText {
            glowActive: popup.textHashGlowActive
            width: parent.width
            height: 27
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            color: Colors.cyan
            text: "DIAG // " + TimeSettings.diagnosticMessage
        }

        TimeHashText {
            glowActive: popup.textHashGlowActive
            width: parent.width
            height: 25
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            color: Colors.orange
            text: "REFERENCE // " + TimeSettings.referenceStatus.toUpperCase()
                  + (TimeSettings.resyncErrorCode
                     ? " // ERROR " + TimeSettings.resyncErrorCode : "")
        }

        TimeHashText {
            glowActive: popup.textHashGlowActive
            width: parent.width
            height: 43
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            color: Colors.yellow
            text: "CONFIRM CONTACTS CONFIGURED TIME SERVERS (YOUR IP IS VISIBLE) AND MAY CHANGE SYSTEM / LOG TIMES. CANCEL ONLY WORKS BEFORE CONFIRM."
        }
    }
}
