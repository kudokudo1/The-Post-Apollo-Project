import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

PanelWindow {
    id: root
    objectName: "tomographWindow"
    property bool menuOpen: false
    function toggle() { menuOpen = !menuOpen }
    property color frameColor: Colors.cyan
    anchors { bottom: true; left: true }
    margins { bottom: 73; left: 15 }
    implicitWidth: Math.max(1, Math.min(420, screen ? screen.width - 30 : 420))
    implicitHeight: Math.max(1, Math.min(360, screen ? screen.height - 165 : 360))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }
    WindowPanelFrame {
        id: panel
        anchors.fill: parent
        anchors.margins: 10
        visible: root.menuOpen
        fillColor: Colors.black
        borderColor: root.frameColor
        borderWidth: 1
        clipContent: true
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10
            Row {
                width: parent.width
                height: 34
                spacing: 7
                GohuText {
                    width: Math.max(0, parent.width - 41)
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "TOMOGRAPH //"
                    color: root.frameColor
                    font.pixelSize: 16
                }
                CloseButton { onCloseRequested: root.menuOpen = false }
            }
            Rectangle { width: parent.width; height: 1; color: root.frameColor }
            GohuText {
                width: parent.width
                text: "SYSTEM ANATOMY"
                color: Colors.white
                font.pixelSize: 14
            }
            GohuText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Service inventory not connected."
                color: Colors.cyan
                font.pixelSize: 12
            }
        }
    }
}
