import QtQuick
import QtQuick.Controls as Controls

Controls.ScrollView {
    id: pane
    property var controller: null
    readonly property bool ready: !!controller && !controller.loading
    implicitHeight: rows.implicitHeight
    contentWidth: availableWidth
    contentHeight: rows.implicitHeight
    clip: true

    Column {
        id: rows
        width: pane.availableWidth
        spacing: 4
        Flow {
            spacing: 5
            width: parent.width
            Controls.Button {
                text: "Preview Factory"
                enabled: pane.ready
                onClicked: pane.controller.perform("preview-factory")
            }
            Controls.Button {
                text: "Save as My Default"
                enabled: pane.ready
                onClicked: pane.controller.perform("save-default")
            }
            Controls.Button {
                text: "Preview My Default"
                enabled: pane.ready && pane.controller.hasDefault
                onClicked: pane.controller.perform("preview-default")
            }
        }
        Flow {
            spacing: 5
            width: parent.width
            Controls.TextField {
                id: label
                width: 142
                maximumLength: 80
                placeholderText: "New preset name"
            }
            Controls.Button {
                text: "Save Preset"
                enabled: pane.ready && label.text.trim().length > 0
                onClicked: pane.controller.perform("save-named",label.text.trim())
            }
            Controls.ComboBox {
                id: names
                width: 142
                model: pane.controller?.names ?? []
                enabled: pane.ready && count > 0
                Accessible.name: "Saved cord presets"
            }
            Controls.Button {
                text: "Preview Preset"
                enabled: pane.ready && names.currentIndex >= 0
                onClicked: pane.controller.perform("preview-named",names.currentText)
            }
            Controls.Button {
                text: "Update Preset"
                enabled: pane.ready && names.currentIndex >= 0
                onClicked: pane.controller.perform("update-named",names.currentText)
                Accessible.description: "Replace the selected saved preset with the current visual cord layout."
            }
        }
        Controls.Button {
            text: "Apply Preview"
            visible: !!pane.controller?.preview
            enabled: pane.ready
            onClicked: pane.controller.applyPreview()
            Accessible.description: "Apply the preview to compatible visual cords without changing audio."
        }
        Controls.Label {
            text: pane.controller?.notice || pane.controller?.startupNotice || "Visual layouts only. Previews do not move plugs or start audio."
            width: parent.width
            wrapMode: Text.Wrap
        }
    }
}
