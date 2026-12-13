import QtQuick
import "../components"

// Original Forest WORK hardware; caller owns menu visibility.
Rectangle {
    id: workshopButton
    property bool workshopOpen: false
    signal workshopToggleRequested()
    width: 54
    height: 32
    color: workshopButton.workshopOpen ? Colors.yellow : Colors.black
    border.width: 1
    border.color: workshopButton.workshopOpen ? Colors.magenta : Colors.cyan
    Accessible.name: "Open Forest Workshop capability reference"
    GohuText {
        anchors.centerIn: parent
        text: "WORK"
        font.pixelSize: 10
        color: workshopButton.workshopOpen ? Colors.magenta : Colors.cyan
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: workshopButton.workshopToggleRequested()
    }
}
