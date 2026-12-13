import QtQuick
import "../widgets/forest/ui2/InteractionTargetLatch.js" as GestureLatch

// Original compact Forest SMALL/AUTO/BIG selector. The view owns its
// current target and authorizes every preference mutation.
Row {
    id: formRow
    property string selectedForm: ""
    property string targetKey: ""
    property var captureContext: null
    property var commitContext: null
    signal invalidateGestures()
    height: 20
    spacing: 3
    Repeater {
        model: ["SMALL", "AUTO", "BIG"]
        delegate: Rectangle {
            required property string modelData
            width: (formRow.width - 2 * formRow.spacing) / 3
            height: formRow.height
            color: formRow.selectedForm === modelData ? Colors.yellow : Colors.black
            border.width: 1
            border.color: formRow.selectedForm === modelData ? Colors.magenta : Colors.cyan
            Accessible.name: "Model form " + modelData
                + (modelData === "AUTO" ? ", routing not connected" : ", local selection")
            GohuText {
                anchors.centerIn: parent
                text: parent.modelData
                color: formRow.selectedForm === parent.modelData ? Colors.magenta : Colors.cyan
                font.pixelSize: 9
            }
            MouseArea {
                id: formPointer
                objectName: "forestModelForm-" + parent.modelData
                anchors.fill: parent
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                property var gestureLatch: GestureLatch.createTargetLatch()
                property var gestureTicket: null
                property var captured: null
                function formTarget() {
                    return visible && enabled && formRow.visible && formRow.enabled
                        ? formRow.targetKey : "";
                }
                function invalidateFormGesture() {
                    gestureLatch.clear();
                    gestureTicket = null;
                    captured = null;
                }
                function beginFormGesture() {
                    const target = formTarget();
                    gestureLatch.observe(target);
                    gestureTicket = gestureLatch.begin(target);
                    captured = gestureTicket && typeof formRow.captureContext === "function"
                        ? formRow.captureContext() : null;
                }
                function commitFormGesture() {
                    const ticket = gestureTicket;
                    const context = captured;
                    gestureTicket = null;
                    captured = null;
                    if (gestureLatch.finish(ticket, formTarget()) && context !== null
                            && typeof formRow.commitContext === "function")
                        return formRow.commitContext(context, parent.modelData);
                    return false;
                }
                function cancelFormGesture(ticket) {
                    if (gestureLatch.cancel(ticket) && gestureTicket === ticket) {
                        gestureTicket = null;
                        captured = null;
                    }
                }
                onVisibleChanged: invalidateFormGesture()
                onEnabledChanged: invalidateFormGesture()
                Connections {
                    target: formRow
                    function onInvalidateGestures() { formPointer.invalidateFormGesture(); }
                    function onTargetKeyChanged() { formPointer.invalidateFormGesture(); }
                    function onSelectedFormChanged() { formPointer.invalidateFormGesture(); }
                }
                onPressed: beginFormGesture()
                onCanceled: invalidateFormGesture()
                onClicked: commitFormGesture()
                onReleased: {
                    const released = gestureTicket;
                    Qt.callLater(function() {
                        formPointer.cancelFormGesture(released);
                    });
                }
            }
        }
    }
}
