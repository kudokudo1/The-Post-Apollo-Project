import QtQuick
import QtQuick.Controls.Basic as Controls
import "../components"

FocusScope {
    id: root
    property bool active: true
    property var options: []
    property var currentOutput: null
    property var preferredOutput: null
    property string requestStatus: ""
    property string outputPurpose: "Choose system sound output"
    property string currentTitle: "CURRENT OUTPUT"
    property string defaultHint: "SYSTEM DEFAULT // APPS MAY KEEP THEIR ROUTE"
    property string activeLabel: "current default"
    property bool alignPopupRight: false
    property real maximumPopupWidth: 320
    property real maximumPopupHeight: 260
    readonly property bool opened: popup.opened
    signal outputRequested(var node)

    function nameOf(node) {
        return node ? String(node.nickname || node.description || node.name || "Output device") : "NONE";
    }

    onActiveChanged: if (!active) popup.close()

    ActionButton {
        id: launcher
        objectName: "mixer-output-launcher"
        anchors.fill: parent
        label: "OUT"
        labelPixelSize: 11
        available: root.active
        selected: popup.opened
        accentColor: Colors.cyan
        Accessible.name: root.outputPurpose
        Accessible.description: "Current output: " + root.nameOf(root.currentOutput)
        onLeftClicked: popup.opened ? popup.close() : popup.open()
    }

    Controls.Popup {
        id: popup
        objectName: "mixer-output-popup"
        // The parent is the square OUT opener. Do not dismiss it on OUT's
        // press: ActionButton owns the toggle on release.
        parent: root
        x: root.alignPopupRight ? root.width - width : 0
        y: root.height + 4
        width: Math.min(root.maximumPopupWidth, 315)
        height: Math.min(root.maximumPopupHeight, Math.max(112, 100 + devices.count * 42))
        padding: 8
        focus: true
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan }
        contentItem: Column {
            spacing: 4
            GohuText {
                width: parent.width
                text: root.currentTitle + " // " + root.nameOf(root.currentOutput)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Colors.white
            }
            GohuText {
                width: parent.width
                text: root.requestStatus || root.defaultHint
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Colors.cyan
            }
            GohuText {
                width: parent.width
                visible: devices.count === 0
                text: "NO PHYSICAL OUTPUTS FOUND"
                color: Colors.white
            }
            Item {
                width: parent.width
                height: Math.max(0, parent.height - y)
                ListView {
                    id: devices
                    objectName: "mixer-outputpicker-list"
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    model: root.options
                    delegate: ActionButton {
                        required property var modelData
                        width: Math.max(0, ListView.view.width - devicesRail.reservedExtent)
                        height: 36
                        label: root.nameOf(modelData)
                        labelPixelSize: 11
                        selected: modelData === root.currentOutput
                        available: root.active && modelData && modelData.ready && !!modelData.audio
                                && modelData !== root.currentOutput && modelData !== root.preferredOutput
                        accentColor: Colors.cyan
                        Accessible.name: label
                           + (modelData === root.currentOutput ? ", " + root.activeLabel
                              : modelData === root.preferredOutput ? ", preferred, not current" : "")
                        onLeftClicked: if (available) root.outputRequested(modelData)
                    }
                }
                NeonScrollBar {
                    id: devicesRail
                    objectName: "mixer-outputpicker-rail"
                    flickable: devices
                    geometryMode: "viewport"
                    accountForContentOrigin: true
                }
            }
        }
    }
}
