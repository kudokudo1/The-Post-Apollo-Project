import QtQuick
import QtQuick.Controls
import "../../components"

// UI only. Validation, capture, recovery and configuration ownership are
// all external. Nothing applies automatically when an editor changes.
Item {
    id: editor
    required property var controller
    required property string outputName
    property Component header: null
    property string draftOutputName: ""
    property string modeKey: ""
    readonly property var outputs: controller ? controller.outputs || [] : []
    readonly property var selectedOutput: outputs.find(output => output.name === outputName) || null
    readonly property var modes: selectedOutput ? selectedOutput.modes || [] : []
    readonly property var selectedMode: modes.find(mode => keyFor(mode) === modeKey) || null
    readonly property bool editing: !!controller && !controller.busy && !controller.previewActive
    readonly property bool canPreview: editing && controller.previewAvailable === true
        && draftOutputName === outputName && !!selectedOutput && !!selectedMode
        && xInput.acceptableInput && yInput.acceptableInput && scaleInput.acceptableInput
    readonly property bool canFinish: !!controller && !controller.busy && controller.previewActive

    function keyFor(mode) {
        return mode ? mode.width + "x" + mode.height + "@" + mode.refresh : "";
    }

    function labelFor(mode) {
        return mode.width + " × " + mode.height + " @ "
            + (mode.refresh / 1000).toFixed(3).replace(/0+$/, "").replace(/\.$/, "") + " Hz";
    }

    function initializeDraft() {
        if (!selectedOutput || draftOutputName === outputName)
            return;
        modeKey = keyFor(selectedOutput.currentMode);
        xInput.text = String(selectedOutput.rect ? selectedOutput.rect.x : 0);
        yInput.text = String(selectedOutput.rect ? selectedOutput.rect.y : 0);
        scaleInput.text = String(selectedOutput.scale || 1);
        draftOutputName = outputName;
    }

    function resetDraft() {
        draftOutputName = "";
        modeKey = "";
        xInput.text = "";
        yInput.text = "";
        scaleInput.text = "";
        initializeDraft();
    }

    Component.onCompleted: resetDraft()
    onOutputNameChanged: Qt.callLater(resetDraft)
    onSelectedOutputChanged: {
        // Read-only refreshes must not discard edits for the same live subject.
        if (!selectedOutput)
            Qt.callLater(resetDraft);
        else if (draftOutputName !== outputName)
            Qt.callLater(initializeDraft);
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

            Loader {
                width: parent.width
                active: editor.header !== null
                sourceComponent: editor.header
            }

            GohuText {
                width: parent.width
                text: "SWAY // DISPLAY"
                visible: editor.controller !== null
                font.pixelSize: 12
                color: Colors.white
            }
            GohuText {
                width: parent.width
                visible: editor.controller !== null
                text: editor.controller && editor.controller.previewActive
                    ? "PREVIEW IS ACTIVE. KEEP OR REVERT BEFORE IT EXPIRES."
                    : editor.controller && editor.controller.previewAvailable === true
                    ? "PREVIEW APPLIES TEMPORARILY."
                    : "DRAFT ONLY // NO DISPLAY CHANGES"
                font.pixelSize: 10
                color: Colors.orange
                wrapMode: Text.Wrap
            }
            ActionButton {
                width: parent.width
                height: 30
                visible: editor.controller !== null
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
                visible: editor.controller !== null
                enabled: editor.editing && editor.modes.length > 0
                model: editor.modes.map(editor.labelFor)
                currentIndex: editor.modes.findIndex(mode => editor.keyFor(mode) === editor.modeKey)
                displayText: currentIndex >= 0 ? currentText : "CHOOSE ADVERTISED MODE"
                Accessible.name: "Sway display resolution and refresh rate"
                onActivated: index => { editor.modeKey = editor.keyFor(editor.modes[index]); }
            }
            Row {
                width: parent.width
                visible: editor.controller !== null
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
                visible: editor.controller !== null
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
                visible: editor.controller !== null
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
                visible: editor.controller !== null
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
                visible: text.length > 0
                textFormat: Text.PlainText
                font.pixelSize: 10
                color: Colors.white
                wrapMode: Text.Wrap
            }
        }
    }
    NeonScrollBar { flickable: scroll; geometryMode: "viewport" }
}
