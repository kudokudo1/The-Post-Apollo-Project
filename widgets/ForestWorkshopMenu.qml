import QtQuick
import "../components"

// Original Forest workshop popup; caller owns profile and placement.
Rectangle {
    id: menu
    property bool profileSupported: false
    signal closeRequested()
    color: "#110319"
    border.width: 1
    border.color: Colors.magenta
    clip: true
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: function(mouse) { mouse.accepted = true; }
        onWheel: function(wheel) { wheel.accepted = true; }
    }
    Item {
        id: workshopHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 7
        height: 34
        GohuText {
            anchors.left: parent.left
            anchors.right: workshopClose.left
            anchors.rightMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            text: "FOREST // WORKSHOPS"
            font.pixelSize: 12
            color: Colors.magenta
            elide: Text.ElideRight
        }
        CrossCloseButton {
            id: workshopClose
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            Accessible.name: "Close Forest Workshops"
            onCloseRequested: menu.closeRequested()
        }
    }
    ForestWorkshopReferenceView {
        anchors.top: workshopHeader.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 7
        profileSupported: menu.profileSupported
    }
}
