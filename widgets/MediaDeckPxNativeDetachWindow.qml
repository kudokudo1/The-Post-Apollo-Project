import QtQuick
import Quickshell

// Native xdg-toplevel. Nothing in this wrapper owns the face or applies
// compositor placement commands. The supplied face remains owned by its dock.
FloatingWindow {
    id: detached
    required property string moduleName
    required property int panelWidth
    required property int panelHeight
    readonly property alias faceHost: faceTray
    readonly property int nameplateHeight: 40
    signal dockRequested()

    title: moduleName + " | Post Apollo"
    visible: false
    color: "#16051f"
    implicitWidth: Math.max(1, panelWidth)
    implicitHeight: Math.max(1, panelHeight) + nameplateHeight
    minimumSize: Qt.size(implicitWidth, implicitHeight)
    maximumSize: minimumSize

    Item {
        anchors.fill: parent
        Item {
            id: faceTray
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom }
            anchors.topMargin: detached.nameplateHeight
            clip: true
        }
        Rectangle {
            height: detached.nameplateHeight
            anchors { left: parent.left; right: parent.right; top: parent.top }
            color: "#282130"
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.top: parent.top
                anchors.topMargin: 5
                text: detached.moduleName + " / DRAG TO MOVE"
                color: "#92ecfc"
                font.pixelSize: 11
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                text: "PORTS STAY ON THE DECK"
                color: "#e8bb8f"
                font.pixelSize: 10
            }
            MouseArea {
                anchors { left: parent.left; right: dockButton.left; top: parent.top; bottom: parent.bottom }
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.SizeAllCursor
                onPressed: (mouse) => {
                    if (!detached.startSystemMove())
                        console.warn("PX sidecar: compositor refused native move");
                }
            }
            Rectangle {
                id: dockButton
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 58
                color: dockMouse.containsMouse ? "#523148" : "#382942"
                Text { anchors.centerIn: parent; text: "DOCK"; color: "white"; font.pixelSize: 11 }
                MouseArea {
                    id: dockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: detached.dockRequested()
                }
            }
        }
    }
}
