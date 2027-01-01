import QtQuick
import "../../components"

Item {
    id: pane
    required property string area
    required property var owner
    property bool panelVisible: visible
    readonly property var node: owner ? owner.selected : null
    readonly property var audio: owner ? owner.selectedAudio : null
    readonly property real actualPercent: audio ? Math.round(audio.volume * 100) : NaN
    readonly property bool canSetVolume: !!owner && owner.writable && Number.isFinite(actualPercent)
    readonly property bool hardware: !!owner && owner.hardwareDetails

    function detail(key) {
        return node && node.ready && node.properties ? String(node.properties[key] || "") : "";
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        anchors.bottomMargin: footer.visible ? footer.height + 6 : 0
        clip: true
        visible: !pane.hardware || pane.area === "overview"
        contentWidth: width
        contentHeight: content.implicitHeight + 8
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        Column {
            id: content
            width: Math.max(0, scroll.width - (scroll.contentHeight > scroll.height ? 17 : 0))
            spacing: 7

            GohuText {
                width: parent.width
                text: pane.area === "subjects" ? "SOUND // SELECT ENDPOINT"
                    : pane.area === "overview" ? "SOUND // CONTROLS" : "SOUND // DETAILS"
                color: Colors.cyan
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                visible: pane.area === "subjects" || pane.area === "overview"
                text: !pane.owner || !pane.owner.connected ? "PipeWire is not ready."
                    : pane.hardware ? "Hardware inventory is separate from live sound controls."
                    : pane.area === "subjects" && !pane.owner.endpoints.length ? "No sound endpoints reported."
                    : pane.node ? pane.owner.label(pane.node) : "Select a playback or microphone endpoint."
                textFormat: Text.PlainText
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
            Repeater {
                model: pane.area === "subjects" && pane.owner && pane.panelVisible
                    ? pane.owner.endpoints : []
                delegate: ActionButton {
                    required property var modelData
                    width: content.width
                    height: 37
                    label: (pane.owner.isPlayback(modelData) ? "OUT // " : "MIC // ") + pane.owner.label(modelData)
                    selected: pane.node === modelData
                    accentColor: pane.owner.isPlayback(modelData) ? Colors.cyan : Colors.magenta
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    Accessible.name: "Select audio endpoint " + label
                    onLeftClicked: if (pane.panelVisible) pane.owner.choose(modelData)
                }
            }
            Column {
                width: parent.width
                visible: pane.area === "overview" && !pane.hardware && !!pane.node
                spacing: 7

                GohuText {
                    objectName: "soundLivePercent"
                    width: parent.width
                    text: !pane.audio ? "Waiting for endpoint details…"
                        : (pane.owner.isPlayback(pane.node) ? "PLAYBACK VOLUME" : "MIC GAIN")
                            + " // " + (Number.isFinite(pane.actualPercent) ? pane.actualPercent + "%" : "Not reported")
                    color: Colors.white
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }
                SelectorSlider {
                    objectName: "soundGainSlider"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, 64)
                    height: 128
                    selectorProfile: "step"
                    compactVerticalStep: true
                    responsiveHardware: true
                    enabledSlider: pane.panelVisible && pane.canSetVolume
                    minimumValue: 0
                    maximumValue: 100
                    currentValue: Number.isFinite(pane.actualPercent) ? pane.actualPercent : 0
                    valueStep: 1
                    valueSuffix: "%"
                    property var gestureNode: null
                    onStepGestureActiveChanged: gestureNode = stepGestureActive ? pane.node : null
                    onValueRequested: value => {
                        if (pane.panelVisible && pane.canSetVolume)
                            pane.owner.setPercent(stepGestureActive ? gestureNode : pane.node, value);
                    }
                }
                GohuText {
                    width: parent.width
                    visible: pane.actualPercent > 100
                    text: "Above 100%. The current level stays until you move the control."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.Wrap
                }
                ActionButton {
                    width: parent.width
                    height: 32
                    visible: pane.actualPercent > 100
                    label: "SET TO 100%"
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    available: pane.canSetVolume
                    accentColor: Colors.orange
                    onLeftClicked: if (pane.panelVisible && available) pane.owner.setPercent(pane.node, 100)
                }
                ActionButton {
                    objectName: "soundMuteButton"
                    width: parent.width
                    height: 32
                    label: pane.audio && pane.audio.muted ? "UNMUTE" : "MUTE"
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    available: !!pane.owner && pane.owner.writable
                    accentColor: Colors.orange
                    onLeftClicked: if (pane.panelVisible && available) pane.owner.toggleMute(pane.node)
                }
            }
            Column {
                width: parent.width
                visible: pane.area === "details" && !!pane.node
                spacing: 7
                GohuText {
                    objectName: "soundDefaultReadout"
                    width: parent.width
                    text: !pane.node ? "" : "ACTIVE DEFAULT // "
                        + (pane.owner.label(pane.owner.actualDefault(pane.node)) || "Not reported")
                        + "\nPREFERRED // "
                        + (pane.owner.label(pane.owner.preferredDefault(pane.node)) || "Not set")
                    textFormat: Text.PlainText
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
                ActionButton {
                    objectName: "soundMakeDefaultButton"
                    width: parent.width
                    height: 32
                    label: "MAKE DEFAULT"
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    available: !!pane.owner && pane.owner.writable && pane.node !== pane.owner.preferredDefault(pane.node)
                    accentColor: Colors.cyan
                    onLeftClicked: if (pane.panelVisible && available) pane.owner.makeDefault(pane.node)
                }
                GohuText {
                    width: parent.width
                    text: !pane.node ? "" : [
                        "ENDPOINT // " + String(pane.node.name || "Not reported"),
                        "DESCRIPTION // " + String(pane.node.description || "Not reported"),
                        "DEVICE // " + (pane.detail("device.description") || pane.detail("device.name") || "Not reported"),
                        "PROFILE // " + (pane.detail("device.profile.description") || pane.detail("device.profile.name") || "Not reported"),
                        "PORT // " + (pane.detail("port.description") || pane.detail("port.name") || "Not reported")
                    ].join("\n")
                    textFormat: Text.PlainText
                    color: Colors.cyan
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
            GohuText {
                width: parent.width
                visible: text.length > 0 && (pane.area === "details" || pane.area === "overview")
                text: pane.owner && !pane.hardware ? pane.owner.message : ""
                color: Colors.orange
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
        }
    }

    NeonScrollBar {
        flickable: scroll
        geometryMode: "viewport"
        gutterContent: content
        visible: scroll.visible && scrollable
    }

    // This footer belongs to the middle bay, outside both scroll bodies.
    Grid {
        id: footer
        objectName: "soundFilterFooter"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: pane.area === "subjects"
        columns: width >= 215 ? 2 : 1
        spacing: 5

        Repeater {
            model: footer.visible ? ["SOUND", "HARDWARE INVENTORY"] : []
            ActionButton {
                required property string modelData
                readonly property bool hardwareFilter: modelData === "HARDWARE INVENTORY"
                objectName: hardwareFilter ? "soundFilterHardware" : "soundFilterSound"
                width: (footer.width - (footer.columns - 1) * footer.spacing) / footer.columns
                height: 30
                label: modelData
                accentColor: Colors.cyan
                selected: pane.hardware === hardwareFilter
                available: !!pane.owner && pane.panelVisible
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                onLeftClicked: if (available && pane.visible) pane.owner.hardwareDetails = hardwareFilter
            }
        }
    }
    Loader {
        anchors.fill: parent
        anchors.bottomMargin: footer.visible ? footer.height + 6 : 0
        active: pane.panelVisible && pane.hardware && pane.area !== "overview"
        sourceComponent: CpuPlusHardwareInventoryPane {
            area: pane.area
            category: "audio-candidate"
            panelVisible: pane.panelVisible && pane.hardware
        }
    }
}
