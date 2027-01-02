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
    readonly property var proposal: buildProposal(outputs, outputName, selectedMode)
    readonly property int remainingSeconds: controller ? Math.max(0, Number(controller.previewRemainingSeconds) || 0) : 0
    readonly property bool editing: !!controller && !controller.busy && !controller.previewActive
    readonly property bool canPreview: editing && controller.previewAvailable === true
        && draftOutputName === outputName && !!selectedOutput && !!selectedMode
        && keyFor(selectedMode) !== keyFor(selectedOutput.currentMode)
        && typeof controller.previewMode === "function"
    readonly property string transactionOutput: controller ? String(controller.previewOutputName || "") : ""
    readonly property bool canKeep: canFinish && remainingSeconds > 0
        && transactionOutput.length > 0 && outputs.some(output => output && output.name === transactionOutput)
        && typeof controller.keep === "function"
    readonly property bool canFinish: !!controller && !controller.busy && controller.previewActive === true

    function keyFor(mode) {
        return mode ? mode.width + "x" + mode.height + "@" + mode.refresh : "";
    }

    function labelFor(mode) {
        return mode.width + " × " + mode.height + " @ "
            + (mode.refresh / 1000).toFixed(3).replace(/0+$/, "").replace(/\.$/, "") + " Hz";
    }

    function proposedRect(output, mode) {
        if (!output || !output.rect)
            return null;
        const rect = output.rect;
        const scale = Number(output.scale);
        const width = mode && scale > 0 ? Math.floor(mode.width / scale) : rect.width;
        const height = mode && scale > 0 ? Math.floor(mode.height / scale) : rect.height;
        if (![rect.x, rect.y, width, height].every(Number.isFinite) || width <= 0 || height <= 0)
            return null;
        return { x: rect.x, y: rect.y, width, height };
    }

    function touches(a, b) {
        const x = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x);
        const y = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
        return x >= 0 && y >= 0 && (x > 0 || y > 0);
    }

    function buildProposal(list, name, mode) {
        const result = { tiles: [], gaps: [], x: 0, y: 0, width: 1, height: 1 };
        if (!name || !mode)
            return result;
        const output = list.find(entry => entry && entry.name === name);
        const before = proposedRect(output, null);
        const after = output && keyFor(mode) === keyFor(output.currentMode) ? before : proposedRect(output, mode);
        if (!before || !after)
            return result;
        let left = before.x, top = before.y;
        let right = before.x + before.width, bottom = before.y + before.height;
        for (const entry of list) {
            if (!entry)
                continue;
            const rect = entry.name === name ? after : proposedRect(entry, null);
            if (!rect)
                continue;
            result.tiles.push({ name: entry.name, selected: entry.name === name, rect });
            if (entry.name !== name && touches(before, rect) && !touches(after, rect))
                result.gaps.push(entry.name);
            left = Math.min(left, rect.x);
            top = Math.min(top, rect.y);
            right = Math.max(right, rect.x + rect.width);
            bottom = Math.max(bottom, rect.y + rect.height);
        }
        result.x = left;
        result.y = top;
        result.width = Math.max(1, right - left);
        result.height = Math.max(1, bottom - top);
        result.before = before;
        return result;
    }

    function initializeDraft() {
        if (!selectedOutput || draftOutputName === outputName)
            return;
        modeKey = keyFor(selectedOutput.currentMode);
        draftOutputName = outputName;
    }

    function resetDraft() {
        draftOutputName = "";
        modeKey = "";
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
                objectName: "swayModePreviewStatus"
                text: editor.controller && editor.controller.previewActive
                    ? (editor.remainingSeconds > 0 ? "PREVIEW // " + (editor.controller.previewOutputName || editor.outputName)
                            + " // " + editor.remainingSeconds + "s LEFT"
                        : "PREVIEW TIME EXPIRED // WAITING FOR REVERT")
                    : editor.controller && editor.controller.previewAvailable === true
                    ? "PREVIEW TEMPORARILY CHANGES RESOLUTION AND REFRESH ONLY."
                    : "DRAFT ONLY // NO DISPLAY CHANGES"
                font.pixelSize: 10
                color: Colors.orange
                wrapMode: Text.Wrap
            }
            ActionButton {
                width: parent.width
                height: 30
                visible: editor.controller !== null
                repeatArtwork: true; repeatLifecycle: ({phase:editor.controller?.readPhase??"idle",progress:-1}); label: "REFRESH SCREENS"
                accentColor: Colors.cyan
                available: editor.editing && editor.controller?.readRetiring!==true
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                onLeftClicked: if (editor.visible && editor.editing && editor.controller?.readRetiring!==true) editor.controller.refresh()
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
            GohuText {
                width: parent.width
                visible: text.length > 0
                text: editor.selectedOutput && editor.selectedOutput.rect
                    ? "FIXED POSITION // " + editor.selectedOutput.rect.x + ", " + editor.selectedOutput.rect.y
                        + "   SCALE // " + editor.selectedOutput.scale : ""
                color: Colors.cyan
                font.pixelSize: 9
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                visible: layoutMap.visible
                text: "PROPOSED LAYOUT // OUTLINE: CURRENT"
                color: Colors.white
                font.pixelSize: 9
                wrapMode: Text.Wrap
            }
            Item {
                id: layoutMap
                objectName: "swayModeProposedLayout"
                width: parent.width
                height: 74
                visible: editor.proposal.tiles.length > 0 && !editor.controller.previewActive
                readonly property var plan: editor.proposal
                readonly property real ratio: Math.max(0, Math.min((width - 4) / plan.width,
                    (height - 4) / plan.height))
                readonly property real insetX: (width - plan.width * ratio) / 2
                readonly property real insetY: (height - plan.height * ratio) / 2
                Repeater {
                    model: layoutMap.visible ? layoutMap.plan.tiles : []
                    Rectangle {
                        id: tile
                        required property var modelData
                        x: layoutMap.insetX + (modelData.rect.x - layoutMap.plan.x) * layoutMap.ratio
                        y: layoutMap.insetY + (modelData.rect.y - layoutMap.plan.y) * layoutMap.ratio
                        width: Math.max(1, modelData.rect.width * layoutMap.ratio)
                        height: Math.max(1, modelData.rect.height * layoutMap.ratio)
                        color: modelData.selected ? Colors.cyan : Colors.black
                        border.color: Colors.cyan
                        GohuText {
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - 4)
                            text: tile.modelData.name
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            color: tile.modelData.selected ? Colors.black : Colors.cyan
                            font.pixelSize: 9
                        }
                    }
                }
                Rectangle {
                    readonly property var before: layoutMap.plan.before || null
                    visible: !!before
                    x: before ? layoutMap.insetX + (before.x - layoutMap.plan.x) * layoutMap.ratio : 0
                    y: before ? layoutMap.insetY + (before.y - layoutMap.plan.y) * layoutMap.ratio : 0
                    width: before ? before.width * layoutMap.ratio : 0
                    height: before ? before.height * layoutMap.ratio : 0
                    color: "transparent"
                    border.color: Colors.white
                }
            }
            GohuText {
                width: parent.width
                visible: layoutMap.visible && editor.proposal.gaps.length > 0
                text: "GAP // May no longer touch " + editor.proposal.gaps.join(", ")
                    + " at fixed positions. Pointer crossing may be affected."
                textFormat: Text.PlainText
                color: Colors.orange
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
            ActionButton {
                width: parent.width
                height: 33
                visible: editor.controller !== null
                objectName: "swayModePreviewButton"
                label: "PREVIEW"
                accentColor: Colors.cyan
                available: editor.canPreview
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                onLeftClicked: {
                    if (editor.visible && editor.canPreview)
                        editor.controller.previewMode(editor.outputName, editor.selectedMode);
                }
            }
            Row {
                width: parent.width
                visible: editor.controller !== null
                spacing: 6
                ActionButton {
                    width: (parent.width - 6) / 2
                    height: 33
                    objectName: "swayModeKeepButton"
                    label: "KEEP"
                    accentColor: Colors.green
                    available: editor.canKeep
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: if (editor.visible && available && typeof editor.controller.keep === "function") editor.controller.keep()
                }
                ActionButton {
                    width: (parent.width - 6) / 2
                    height: 33
                    objectName: "swayModeRevertButton"
                    label: "REVERT"
                    accentColor: Colors.orange
                    available: editor.canFinish
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: if (editor.visible && editor.canFinish && typeof editor.controller.revert === "function") editor.controller.revert()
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
    NeonScrollBar { flickable: scroll; geometryMode: "viewport"; gutterContent: content }
}
