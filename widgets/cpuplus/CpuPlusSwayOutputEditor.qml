import QtQuick
import QtQuick.Controls
import "../../components"

// UI only. Validation, capture, recovery and configuration ownership are
// all external. Nothing applies automatically when an editor changes.
Item {
    id: editor
    required property var controller
    property string outputName: ""
    property string modeKey: ""
    readonly property var outputs: controller ? controller.outputs || [] : []
    readonly property var selectedOutput: outputs.find(output => output.name === outputName) || null
    readonly property var modes: selectedOutput ? selectedOutput.modes || [] : []
    readonly property var selectedMode: modes.find(mode => keyFor(mode) === modeKey) || null
    readonly property bool editing: !!controller && !controller.busy && !controller.previewActive
    readonly property bool canPreview: editing && controller.previewAvailable === true
        && !!selectedOutput && !!selectedMode
        && xInput.acceptableInput && yInput.acceptableInput && scaleInput.acceptableInput
    readonly property bool canFinish: !!controller && !controller.busy && controller.previewActive

    function keyFor(mode) {
        return mode ? mode.width + "x" + mode.height + "@" + mode.refresh : "";
    }

    function labelFor(mode) {
        return mode.width + " × " + mode.height + " @ "
            + (mode.refresh / 1000).toFixed(3).replace(/0+$/, "").replace(/\.$/, "") + " Hz";
    }

    function draft(output) {
        if (!editing || !output)
            return;
        outputName = output.name;
        modeKey = keyFor(output.currentMode);
        xInput.text = String(output.rect ? output.rect.x : 0);
        yInput.text = String(output.rect ? output.rect.y : 0);
        scaleInput.text = String(output.scale || 1);
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: content
            width: Math.max(0, scroll.width - 17)
            spacing: 7

            GohuText {
                width: parent.width
                text: "SWAY // DISPLAY"
                font.pixelSize: 12
                color: Colors.white
            }
            GohuText {
                width: parent.width
                text: "PREVIEW APPLIES TEMPORARILY. KEEP OR REVERT BEFORE IT EXPIRES."
                font.pixelSize: 10
                color: Colors.orange
                wrapMode: Text.Wrap
            }
            ActionButton {
                width: parent.width
                height: 30
                label: "REFRESH SCREENS"
                accentColor: Colors.cyan
                available: editor.editing
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                onLeftClicked: if (editor.visible && editor.editing) editor.controller.refresh()
            }
            ComboBox {
                width: parent.width
                height: 34
                enabled: editor.editing
                textRole: "name"
                model: editor.outputs
                currentIndex: editor.outputs.findIndex(output => output.name === editor.outputName)
                displayText: currentIndex >= 0 ? currentText : "CHOOSE DISPLAY"
                Accessible.name: "Sway display to configure"
                onActivated: index => editor.draft(editor.outputs[index])
            }
            ComboBox {
                width: parent.width
                height: 34
                enabled: editor.editing && editor.modes.length > 0
                model: editor.modes.map(editor.labelFor)
                currentIndex: editor.modes.findIndex(mode => editor.keyFor(mode) === editor.modeKey)
                displayText: currentIndex >= 0 ? currentText : "CHOOSE ADVERTISED MODE"
                Accessible.name: "Sway display resolution and refresh rate"
                onActivated: index => { editor.modeKey = editor.keyFor(editor.modes[index]); }
            }
            Row {
                width: parent.width
                spacing: 4
                Repeater {
                    model: ["POSITION X", "POSITION Y", "SCALE"]
                    GohuText {
                        required property string modelData
                        width: (parent.width - 8) / 3
                        color: Colors.cyan
                        font.pixelSize: 9
                        text: modelData
                        elide: Text.ElideRight
                    }
                }
            }
            Row {
                width: parent.width
                spacing: 4
                TextField {
                    id: xInput
                    width: (parent.width - 8) / 3
                    placeholderText: "X"
                    Accessible.name: "Display position X"
                    readOnly: !editor.editing || !editor.selectedOutput
                    validator: IntValidator { bottom: -32768; top: 32767 }
                }
                TextField {
                    id: yInput
                    width: (parent.width - 8) / 3
                    placeholderText: "Y"
                    Accessible.name: "Display position Y"
                    readOnly: !editor.editing || !editor.selectedOutput
                    validator: IntValidator { bottom: -32768; top: 32767 }
                }
                TextField {
                    id: scaleInput
                    width: (parent.width - 8) / 3
                    placeholderText: "SCALE"
                    Accessible.name: "Display scale"
                    readOnly: !editor.editing || !editor.selectedOutput
                    validator: DoubleValidator {
                        locale: "C"
                        bottom: 0.5
                        top: 4
                        decimals: 4
                        notation: DoubleValidator.StandardNotation
                    }
                }
            }
            ActionButton {
                width: parent.width
                height: 33
                label: "PREVIEW"
                accentColor: Colors.cyan
                available: editor.canPreview
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                onLeftClicked: {
                    if (editor.visible && editor.canPreview)
                        editor.controller.preview(editor.outputName, editor.selectedMode,
                            Number(xInput.text), Number(yInput.text), Number(scaleInput.text));
                }
            }
            Row {
                width: parent.width
                spacing: 6
                ActionButton {
                    width: (parent.width - 6) / 2
                    height: 33
                    label: "KEEP"
                    accentColor: Colors.green
                    available: editor.canFinish
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: if (editor.visible && editor.canFinish) editor.controller.keep()
                }
                ActionButton {
                    width: (parent.width - 6) / 2
                    height: 33
                    label: "REVERT"
                    accentColor: Colors.orange
                    available: editor.canFinish
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: if (editor.visible && editor.canFinish) editor.controller.revert()
                }
            }
            GohuText {
                width: parent.width
                text: editor.controller ? String(editor.controller.statusText || "") : ""
                textFormat: Text.PlainText
                font.pixelSize: 10
                color: Colors.white
                wrapMode: Text.Wrap
            }
        }
    }
    NeonScrollBar { flickable: scroll; geometryMode: "viewport" }
}
