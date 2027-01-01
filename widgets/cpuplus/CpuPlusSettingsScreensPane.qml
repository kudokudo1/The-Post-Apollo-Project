import QtQuick
import "../../components"

// The middle bay picks a subject only. Bar placement and Sway actions
// remain separate, explicit controls in the left bay.
Item {
    id: pane
    property string area: "selection"
    property string subjectName: ""
    property var displaySettings: null
    property var swayDisplayControl: null
    signal subjectRequested(string name)
    readonly property var outputs: displaySettings ? displaySettings.outputs : []
    readonly property var subject: findScreen(outputs, subjectName)
    readonly property var swaySubject:
        swayDisplayControl ? findScreen(swayDisplayControl.outputs, subjectName) : null
    readonly property string preferred: displaySettings
        ? String(displaySettings.preferredOutputName || "") : ""
    readonly property var effective: displaySettings ? displaySettings.effectiveOutput : null
    readonly property bool previewActive: !!swayDisplayControl && swayDisplayControl.previewActive === true
    readonly property bool canPlaceBars: displaySettings !== null
        && displaySettings.ready && !displaySettings.saving && !previewActive
        && typeof displaySettings.selectOutput === "function"

    function findScreen(list, name) {
        if (!list || !name)
            return null;
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].name === name)
                return list[i];
        }
        return null;
    }

    function choose(name) {
        if (area !== "overview" || !visible || !canPlaceBars)
            return;
        // Empty means Automatic, never a monitor subject. Refuse stale names.
        if (name !== "" && (!subject || name !== subject.name))
            return;
        displaySettings.selectOutput(name);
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

            GohuText {
                width: parent.width
                text: pane.outputs.length ? "SELECT A MONITOR" : "NO CONNECTED MONITORS"
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
            Repeater {
                model: screenScroll.visible ? pane.outputs : []
                delegate: ActionButton {
                    required property var modelData
                    width: choices.width
                    height: 37
                    label: modelData ? String(modelData.name || "") : ""
                    accentColor: Colors.cyan
                    selected: label.length > 0 && pane.subjectName === label
                    available: label.length > 0 && !pane.previewActive
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    Accessible.name: "Select monitor " + label
                    onLeftClicked: {
                        if (pane.visible && available && pane.findScreen(pane.outputs, label))
                            pane.subjectRequested(label);
                    }
                }
            }
        }
    }
    NeonScrollBar {
        flickable: screenScroll
        geometryMode: "viewport"
        gutterContent: choices
        visible: screenScroll.visible && scrollable
    }

    Loader {
        anchors.fill: parent
        active: pane.visible && pane.area === "overview"
        sourceComponent: CpuPlusSwayOutputEditor {
            controller: pane.swayDisplayControl
            outputName: pane.subject ? pane.subject.name : ""
            header: Component {
                Column {
                    spacing: 6
                    GohuText {
                        width: parent.width
                        text: "POST APOLLO // BAR DISPLAY"
                        color: Colors.white
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                    ActionButton {
                        width: parent.width
                        height: 32
                        label: "USE THIS DISPLAY FOR BARS"
                        accentColor: Colors.cyan
                        selected: !!pane.subject && pane.preferred === pane.subject.name
                        available: pane.canPlaceBars && !!pane.subject
                        acceptedButtons: Qt.LeftButton
                        keyboardActivationSignal: "leftClicked"
                        onLeftClicked: { if (pane.subject) pane.choose(pane.subject.name); }
                    }
                    ActionButton {
                        width: parent.width
                        height: 32
                        label: "AUTOMATIC"
                        accentColor: Colors.cyan
                        selected: !!pane.displaySettings && pane.preferred === ""
                        available: pane.canPlaceBars
                        acceptedButtons: Qt.LeftButton
                        keyboardActivationSignal: "leftClicked"
                        onLeftClicked: pane.choose("")
                    }
                    GohuText {
                        objectName: "shellDisplayPendingApplication"
                        width: parent.width
                        text: pane.displaySettings?.statusText || ""
                        color: pane.displaySettings?.pendingApplication ? Colors.orange : Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                        visible: text.length > 0
                    }
                    GohuText {
                        width: parent.width
                        text: "Bar placement does not change monitor settings. Saved display applies on the next shell reload."
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: 8
        visible: pane.area === "details"

        GohuText {
            width: parent.width
            color: Colors.white
            text: pane.subject ? String(pane.subject.name)
                : pane.subjectName ? "SELECTED MONITOR DISCONNECTED" : "SELECT A MONITOR"
            textFormat: Text.PlainText
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width
            color: Colors.cyan
            text: pane.subject ? pane.subject.width + " × " + pane.subject.height + " LOGICAL PX" : ""
            visible: text.length > 0
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width
            color: Colors.white
            text: pane.swaySubject && pane.swaySubject.rect
                ? "POSITION // " + pane.swaySubject.rect.x + ", " + pane.swaySubject.rect.y
                    + "   SCALE // " + pane.swaySubject.scale : ""
            visible: text.length > 0
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width
            color: Colors.white
            text: "BARS NOW // " + (pane.effective ? pane.effective.name : "NO BAR OUTPUT")
                + "\nNEXT LAUNCH // " + (pane.preferred || "AUTOMATIC")
            textFormat: Text.PlainText
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width
            color: Colors.orange
            text: pane.displaySettings ? String(pane.displaySettings.statusText || "") : ""
            textFormat: Text.PlainText
            visible: text.length > 0
            font.pixelSize: 9
            wrapMode: Text.Wrap
        }
    }
}
