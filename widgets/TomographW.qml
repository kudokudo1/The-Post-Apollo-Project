import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services/tomograph/ServiceCatalog.js" as Catalog

PanelWindow {
    id: root
    objectName: "tomographWindow"
    property bool menuOpen: false
    function toggle() { menuOpen = !menuOpen }
    readonly property var catalogRows: Catalog.entries()
    property string selectedServiceId: ""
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
                text: root.catalogRows.length + " SOURCE RECORDS // PARTIAL INVENTORY"
                color: Colors.cyan
                font.pixelSize: 12
            }
            NeonScrollPaneV2 {
                width: parent.width
                height: Math.max(0, parent.height - y)
                contentExtent: catalogContent.implicitHeight
                Column {
                    id: catalogContent
                    width: Math.max(0, parent.width - 24)
                    spacing: 6
                    Repeater {
                        model: root.menuOpen ? root.catalogRows : []
                        delegate: Column {
                            required property var modelData
                            width: catalogContent.width
                            spacing: 4
                            ActionButton {
                                width: parent.width
                                height: 30
                                label: modelData.label
                                accentColor: Colors.cyan
                                selected: root.selectedServiceId === modelData.id
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.selectedServiceId =
                                    selected ? "" : modelData.id
                            }
                            GohuText {
                                width: parent.width
                                visible: root.selectedServiceId === modelData.id
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                color: Colors.white
                                font.pixelSize: 12
                                text: modelData.domain + " // " + modelData.kind
                                    + "\nID // " + modelData.id
                                    + "\nSOURCE // " + modelData.source
                                    + "\nOWNER // " + modelData.owner
                                    + "\n" + modelData.detail
                                    + "\nDEFINED // SOURCE VERIFIED"
                                    + "\nINSTANCE / ACTIVITY / HEALTH // UNKNOWN"
                            }
                        }
                    }
                }
            }
        }
    }
}
