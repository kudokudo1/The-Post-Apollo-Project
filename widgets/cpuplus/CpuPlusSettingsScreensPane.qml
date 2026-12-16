import QtQuick
import "../../components"

// Displays shell-owned state only. Choosing an output moves Post Apollo
// bars; it does not configure the compositor or connected monitors.
Item {
    id: pane
    property string area: "selection"
    property var displaySettings: null
    property var swayDisplayControl: null
    readonly property var outputs: displaySettings ? displaySettings.outputs : []
    readonly property string preferred: displaySettings
        ? String(displaySettings.preferredOutputName || "") : ""
    readonly property var effective: displaySettings ? displaySettings.effectiveOutput : null
    readonly property bool canSelect: displaySettings !== null
        && displaySettings.ready && !displaySettings.saving
        && typeof displaySettings.selectOutput === "function"

    function choose(name) {
        if (!visible || !canSelect)
            return;
        displaySettings.selectOutput(name);
    }

    Column {
        width: parent.width
        spacing: 8
        visible: pane.area === "overview" && pane.swayDisplayControl === null

        GohuText {
            width: parent.width
            color: Colors.white
            text: "POST APOLLO // BAR DISPLAY"
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        GohuText {
            width: parent.width
            color: Colors.cyan
            text: pane.displaySettings
                ? ("CURRENT // " + (pane.effective ? pane.effective.name : "NO BAR OUTPUT"))
                : "DISPLAY SETTINGS UNAVAILABLE"
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width
            color: Colors.white
            text: "PREFERENCE // " + (pane.preferred || "AUTOMATIC")
            font.pixelSize: 10
            wrapMode: Text.Wrap
            visible: pane.displaySettings !== null
        }
        GohuText {
            width: parent.width
            color: Colors.orange
            text: pane.displaySettings ? String(pane.displaySettings.statusText || "") : ""
            textFormat: Text.PlainText
            font.pixelSize: 10
            wrapMode: Text.Wrap
            visible: text.length > 0
        }
    }

    Flickable {
        id: screenScroll
        anchors.fill: parent
        visible: pane.area === "selection"
        contentWidth: width
        contentHeight: choices.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        clip: true

        Column {
            id: choices
            width: Math.max(0, screenScroll.width - (screenScroll.contentHeight > screenScroll.height ? 17 : 0))
            spacing: 6

            ActionButton {
                width: parent.width
                height: 34
                label: "AUTOMATIC"
                accentColor: Colors.cyan
                selected: pane.displaySettings !== null && pane.preferred === ""
                available: pane.canSelect
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                Accessible.name: "Choose the bar display automatically"
                onLeftClicked: pane.choose("")
            }
            Repeater {
                model: screenScroll.visible ? pane.outputs : []
                delegate: ActionButton {
                    required property var modelData
                    width: choices.width
                    height: 37
                    label: modelData ? String(modelData.name || "") : ""
                    accentColor: Colors.cyan
                    selected: label.length > 0 && pane.preferred === label
                    available: pane.canSelect && label.length > 0
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    Accessible.name: "Move Post Apollo bars to " + label
                    onLeftClicked: pane.choose(label)
                }
            }
        }
    }
    NeonScrollBar {
        flickable: screenScroll
        geometryMode: "viewport"
        visible: screenScroll.visible && scrollable
    }

    Loader {
        anchors.fill: parent
        active: pane.visible && pane.area === "overview" && pane.swayDisplayControl !== null
        sourceComponent: CpuPlusSwayOutputEditor { controller: pane.swayDisplayControl }
    }

    Column {
        width: parent.width
        spacing: 8
        visible: pane.area === "details"
        GohuText {
            width: parent.width
            color: Colors.white
            text: "CONNECTED SCREENS // " + pane.outputs.length
                + (pane.effective ? "\nBAR DISPLAY // " + pane.effective.name : "")
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        Flickable {
            id: detailsScroll
            width: parent.width
            height: Math.max(0, pane.height - 88)
            contentWidth: width
            contentHeight: details.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            clip: true

            Column {
                id: details
                width: parent.width
                spacing: 5

                Repeater {
                    model: pane.visible && pane.area === "details" ? pane.outputs : []
                    GohuText {
                        required property var modelData
                        width: details.width
                        text: modelData ? (String(modelData.name || "") + " // "
                              + modelData.width + " × " + modelData.height) : ""
                        textFormat: Text.PlainText
                        color: pane.effective && modelData
                            && pane.effective.name === modelData.name ? Colors.cyan : Colors.white
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
        GohuText {
            width: parent.width
            color: Colors.orange
            text: "BAR PLACEMENT ONLY // DOES NOT CHANGE SCREEN SIZE OR ARRANGEMENT"
            font.pixelSize: 9
            wrapMode: Text.Wrap
        }
    }
}
