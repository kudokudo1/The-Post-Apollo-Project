import QtQuick
import "../../components"

// SYSTEM-only filter strip. Use the canonical action chassis directly:
// no label-dependent Row geometry or bespoke hover palette. System ALL uses the shared Console mark.
Flow {
    id: root
    property var choices: []
    property string selectedKey: "ALL"
    signal targetRequested(string key)
    spacing: 4

    Repeater {
        model: root.visible ? root.choices : []
        ActionButton {
            id: filter
            required property var modelData
            objectName: "cpuplusSystemTarget-" + String(modelData.key)
            width: 36
            height: 36
            accentColor: Colors.resourceColor(modelData.key)
            selected: root.selectedKey === String(modelData.key)
            contentGlowSelectedOpacity: 0.95
            normalFace: true
            label: modelData.key === "ALL" ? "" : String(modelData.symbol || "")
            contentGlowSource: systemArtwork.item || labelItem
            trackCustomGlowLocally: modelData.key === "ALL"
            Loader {
                id: systemArtwork
                active: modelData.key === "ALL"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(parent.width - 4, parent.height - 4, 30))
                height: width
                sourceComponent: ApolloConsoleArtwork {
                    buttonFaceInk: filter.pressed || filter.hovered || filter.selected || filter.cursorPrimaryNotActivated
                        ? filter.foregroundColor : "transparent"
                }
            }
            labelPixelSize: 24
            contentPadding: 0
            labelElide: Text.ElideNone
            acceptedButtons: Qt.LeftButton
            Accessible.name: String(modelData.name || "")
            Accessible.role: Accessible.Button
            Accessible.onPressAction: root.targetRequested(String(modelData.key))
            onLeftClicked: root.targetRequested(String(modelData.key))
        }
    }
}
