import QtQuick

// One pointer lifetime for a movable jack. The host owns geometry and audio policy.
MouseArea {
    id: area
    property Item pointerSpace: parent
    property bool pickerAvailable: false
    property bool pickupAllowed: true
    property real pickupMinY: 0
    property real pullThreshold: 5
    readonly property bool pulled: contact.pulled
    signal pullArmed()
    signal pullMoved(point delta)
    signal pullEnded()
    signal pickOutput()

    QtObject {
        id: contact
        property bool held: false
        property bool pulled: false
        property point start: Qt.point(0, 0)
    }
    hoverEnabled: enabled
    acceptedButtons: Qt.LeftButton | (pickerAvailable ? Qt.RightButton : Qt.NoButton)
    preventStealing: true
    cursorShape: pulled ? Qt.ClosedHandCursor : Qt.OpenHandCursor

    function finish() {
        if (!contact.held) return;
        contact.held = false;
        contact.pulled = false;
        pullEnded();
    }
    onPressed: mouse => {
        if (mouse.button !== Qt.LeftButton) return;
        if (!pickupAllowed || mouse.y < pickupMinY) {
            mouse.accepted = false;
            return;
        }
        contact.start = mapToItem(pointerSpace, mouse.x, mouse.y);
        contact.held = true;
        pullArmed();
    }
    onPositionChanged: mouse => {
        if (!contact.held) return;
        const p = mapToItem(pointerSpace, mouse.x, mouse.y);
        const dx = p.x - contact.start.x, dy = p.y - contact.start.y;
        if (!contact.pulled && dx * dx + dy * dy < pullThreshold * pullThreshold) return;
        pullMoved(Qt.point(dx, dy));
        contact.pulled = true;
    }
    onReleased: mouse => { if (mouse.button === Qt.LeftButton) finish(); }
    onCanceled: finish()
    onEnabledChanged: { if (!enabled) finish(); }
    onClicked: mouse => { if (mouse.button === Qt.RightButton && pickerAvailable) pickOutput(); }
}
