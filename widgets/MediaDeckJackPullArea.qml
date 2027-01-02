import QtQuick

// One pointer lifetime for a movable jack. The host owns geometry and audio policy.
MouseArea {
    id: area
    property Item pointerSpace: parent
    property bool pickerAvailable: false
    property bool desktopSaveAvailable: false
    property bool unplugAvailable:false
    property string unplugWitness:""
    property var unplugHit:null
    signal unplugRequested()
    signal desktopSave()
    property bool cordMiddleAvailable: false
    property bool cordMiddleDoubleAvailable: false
    property bool pickupAllowed: true
    property real pickupMinY: 0
    property real pullThreshold: 5
    readonly property bool pulled: contact.pulled
    readonly property point pullOrigin: contact.start
    readonly property int pullModifiers: contact.modifiers
    signal pullArmed()
    signal pullMoved(point delta)
    signal pullEnded(point position, bool dropped)
    signal pickOutput()
    signal cordMiddleClicked()
    signal cordMiddleDoubleClicked()

    QtObject {
        id: contact
        property bool held: false
        property bool pulled: false
        property point start: Qt.point(0, 0)
        property int modifiers: Qt.NoModifier
        property string rightUnplug:""
    }
    hoverEnabled: enabled
    acceptedButtons: Qt.LeftButton | (pickerAvailable || desktopSaveAvailable || unplugAvailable ? Qt.RightButton : Qt.NoButton)
        | (cordMiddleAvailable ? Qt.MiddleButton : Qt.NoButton)
    preventStealing: true
    cursorShape: pulled ? Qt.ClosedHandCursor : Qt.OpenHandCursor

    function finish(position, release) {
        if (!contact.held) return;
        const wasPulled = contact.pulled;
        contact.held = false;
        contact.pulled = false;
        pullEnded(position ?? Qt.point(0, 0), release === true && wasPulled);
    }
    onPressed: mouse => {
        if (mouse.button === Qt.RightButton) {
            contact.rightUnplug=unplugAvailable&&!(mouse.modifiers&Qt.ShiftModifier)
                &&(typeof unplugHit!=="function"||unplugHit(Qt.point(mouse.x,mouse.y)))?unplugWitness:"";
            return;
        }
        if (mouse.button !== Qt.LeftButton) return;
        if (!pickupAllowed || mouse.y < pickupMinY) {
            mouse.accepted = false;
            return;
        }
        contact.start = mapToItem(pointerSpace, mouse.x, mouse.y);
        contact.modifiers = mouse.modifiers;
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
    onReleased: mouse => {
        if (mouse.button === Qt.LeftButton) finish(mapToItem(pointerSpace, mouse.x, mouse.y), true);
    }
    onCanceled: {contact.rightUnplug="";finish();}
    onEnabledChanged: { if (!enabled) finish(); }
    onDoubleClicked: mouse => {
        // Leave existing left/right behavior alone; accept only the cable
        // double-middle gesture so it does not emit another single click.
        mouse.accepted = mouse.button === Qt.MiddleButton && cordMiddleAvailable && cordMiddleDoubleAvailable;
        if (mouse.accepted) cordMiddleDoubleClicked();
    }
    onClicked: mouse => {
        if (mouse.button === Qt.RightButton && desktopSaveAvailable && (mouse.modifiers & Qt.ShiftModifier)) desktopSave();
        else if (mouse.button === Qt.RightButton && contact.rightUnplug) {
            const exact=contact.rightUnplug;contact.rightUnplug="";
            if(unplugAvailable&&unplugWitness===exact)unplugRequested();
        }
        else if (mouse.button === Qt.RightButton && pickerAvailable) pickOutput();
        else if (mouse.button === Qt.MiddleButton && cordMiddleAvailable) cordMiddleClicked();
    }
}
