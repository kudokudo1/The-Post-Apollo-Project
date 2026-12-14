import Quickshell
import QtQuick
import Quickshell.Wayland
import "../components"

// SHELF // S.47 visual preview. File operations and the window are a later assignment.
PanelWindow {
    id: shelfDock
    objectName: "shelfDock"
    anchors { bottom: true; right: true }
    margins { bottom: 10; right: 73 }
    implicitWidth: 70
    implicitHeight: 70
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: shelfButton }

    DockButton {
        id: shelfButton
        objectName: "postApolloShelfButton"
        width: 50
        height: 50
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        radius: 0
        borderEnabled: true
        normalBorderColor: Colors.white
        normalDockGlowColor: Colors.blue
        // Keep the multicolor SVG crisp. The shared rear/perimeter glow is blue.
        contentGlowEnabled: false
        // Visual qualification only; no pretend file-manager action.
        acceptedButtons: Qt.NoButton
        Accessible.name: "Shelf"
        Accessible.description: "Shelf artwork preview; file manager not yet connected"

        Image {
            anchors.centerIn: parent
            // S.47's visible bounds are slightly above the viewBox midpoint.
            anchors.verticalCenterOffset: 1
            width: 48
            height: 48
            fillMode: Image.PreserveAspectFit
            source: "../assets/shelf/shelf-s47.svg"
        }
    }
}
