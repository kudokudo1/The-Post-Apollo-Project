import QtQuick
import "../components"
import "ApolloSongCordInventory.js" as Cords

// Receiver face controls, not a second jack picker or an audio route owner.
Item {
    id: panel
    objectName: "mediaDeckReceiverTraceControls"
    required property var registry
    required property var output
    required property bool ready
    readonly property var portNames: [
        ["receiver:in-1","IN 1"], ["receiver:in-2","IN 2"],
        ["receiver:in-3","IN 3"], ["receiver:in-4","IN 4"],
        ["receiver:send-1","LIB SEND"], ["receiver:send-2","RAD SEND"],
        ["receiver:send-3","EMP SEND"],
        ["receiver:left-1","LEFT 1"], ["receiver:left-2","LEFT 2"],
        ["receiver:left-3","LEFT 3"], ["receiver:left-4","LEFT 4"],
        ["receiver:left-5","LEFT 5"], ["receiver:left-6","LEFT 6"],
        ["receiver:empress-in","EMP IN"]
    ]
    readonly property var ports: !ready ? [] : portNames.filter(entry =>
        registry?.current(entry[0])?.visible === true)
    property string selectedId: ""
    readonly property int selection: Math.max(0, ports.findIndex(entry => entry[0] === selectedId))
    readonly property var currentPort: ports[selection] ?? null
    property string traceFeedback: ""
    onCurrentPortChanged: traceFeedback = ""
    function cycle() {
        if (ports.length < 2) return;
        selectedId = ports[(selection + 1) % ports.length][0];
    }
    function trace() {
        const port = currentPort;
        if (!ready || !visible || !port || registry?.current(port[0])?.visible !== true) return false;
        const ok = Cords.traceConnectedPort(output, port[0]);
        traceFeedback = ok ? "TRACING" : "NO TRACE";
        feedbackTimer.restart();
        return ok;
    }
    Timer { id: feedbackTimer; interval: 760; onTriggered: panel.traceFeedback = "" }
    ActionButton {
        id: choosePort
        objectName: "mediaDeckReceiverPatchPort"
        width: parent.width - 68
        height: parent.height
        normalFace: true
        acceptedButtons: Qt.LeftButton
        activeFocusOnTab: available
        label: panel.currentPort ? (width < 90 ? "" : "PATCH  ") + panel.currentPort[1] : "PATCH"
        labelPixelSize: 9
        available: panel.ready && panel.ports.length > 1
        Accessible.name: panel.currentPort ? "Receiver patch port " + panel.currentPort[1] + ". Next port." : "Receiver patch ports"
        Accessible.onPressAction: if (available) panel.cycle()
        onLeftClicked: panel.cycle()
        Keys.onSpacePressed: event => { if (available && !event.isAutoRepeat) panel.cycle(); }
    }
    ActionButton {
        objectName: "mediaDeckReceiverTrace"
        anchors.right: parent.right
        width: 63
        height: parent.height
        normalFace: true
        acceptedButtons: Qt.LeftButton
        activeFocusOnTab: available
        label: panel.traceFeedback || "TRACE"
        labelPixelSize: 9
        available: panel.ready && !!panel.currentPort
        Accessible.name: panel.currentPort ? "Trace cord at Receiver " + panel.currentPort[1] : "Trace Receiver cord"
        Accessible.description: panel.traceFeedback === "NO TRACE" ? "No visible connected cord at this port." : "Highlights a connected cord without moving it."
        Accessible.onPressAction: if (available) panel.trace()
        onLeftClicked: panel.trace()
        Keys.onSpacePressed: event => { if (available && !event.isAutoRepeat) panel.trace(); }
    }
}
