import QtQuick
import "../components"

// CREDENZA // Visual launcher hosted by the shared bottom dock panel.
DockButton {
    id: shelfDock
    property bool menuOpen: false
    signal toggleRequested()
    objectName: "postApolloShelfButton"
    width: 50
    height: 50
    radius: 0
    borderEnabled: true
    normalBorderColor: Colors.white
    normalDockGlowColor: Colors.blue
    // Keep the multicolor SVG crisp. The shared rear/perimeter glow is blue.
    contentGlowEnabled: false
    open: shelfDock.menuOpen
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Credenza"
    Accessible.description: "Open or close Credenza"
    onLeftClicked: shelfDock.toggleRequested()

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
