import QtQuick
import "../../components"

// Presentation only. The retained audio owner supplies a current snapshot and
// handles gestures. No microphone, player, conversation owner or history here.
// A mode change is a display change, never a request to start audio.
Column {
    id: root
    property string mode: "TALK"
    property var controlSnapshot: null
    property var viewLease: null
    readonly property bool knownMode: ["TALK","TRANSCRIBE","READ"].indexOf(mode) >= 0
    readonly property bool current: knownMode && controlSnapshot !== null
        && viewLease !== null && controlSnapshot.lease === viewLease
        && controlSnapshot.mode === mode && controlSnapshot.verified === true
    signal actionRequested(var lease, string mode, string action)

    function actionsForMode() {
        if (mode === "TALK")
            return ["START","FINISH","MUTE","UNMUTE","RESUME","STOP","END"];
        if (mode === "TRANSCRIBE")
            return ["LISTEN","FINISH","CANCEL","INSERT"];
        if (mode === "READ")
            return ["READ","STOP"];
        return [];
    }
    function allowed(action) {
        return current && actionsForMode().indexOf(action) >= 0
            && Array.isArray(controlSnapshot.allowed)
            && controlSnapshot.allowed.indexOf(action) >= 0;
    }
    function request(action, capturedLease, capturedMode) {
        if (capturedLease !== viewLease || capturedMode !== mode || !allowed(action))
            return false;
        actionRequested(capturedLease, capturedMode, action);
        return true;
    }
    spacing: 6
    GohuText {
        width: parent.width
        height: 20
        text: root.mode + " // " + (root.current && typeof root.controlSnapshot.status === "string"
            ? root.controlSnapshot.status : "HELD")
        color: root.current ? Colors.cyan : Colors.orange
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    Grid {
        width: parent.width
        columns: Math.max(1, Math.min(4, Math.floor(width / 82)))
        spacing: 4
        Repeater {
            model: root.actionsForMode()
            ActionButton {
                required property string modelData
                property var capturedLease: null
                property string capturedMode: ""
                width: Math.max(1, (parent.width - (parent.columns - 1) * parent.spacing) / parent.columns)
                height: 32
                label: modelData === "START" ? "TALK" : modelData
                accentColor: ["STOP","END","CANCEL"].indexOf(modelData) >= 0 ? Colors.red
                    : ["START","LISTEN","FINISH","READ"].indexOf(modelData) >= 0 ? Colors.orange : Colors.cyan
                acceptedButtons: Qt.LeftButton
                available: root.allowed(modelData)
                onPressStateChanged: pressed => {
                    if (pressed) { capturedLease = root.viewLease; capturedMode = root.mode; }
                }
                onLeftClicked: root.request(modelData, capturedLease, capturedMode)
            }
        }
    }
}
