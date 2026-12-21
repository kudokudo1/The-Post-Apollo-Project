import QtQuick

// A session-only, one-axis rail control. The owner supplies a real painted
// seat and the available travel; this grip never detaches or moves the case.
MouseArea {
    id: grip
    required property real travelLimit
    required property string moduleName
    property real requestedTravel: 0
    property real previewTravel: -1
    readonly property real travel: clamp(previewTravel >= 0 ? previewTravel : requestedTravel)
    property real pressY: 0
    property real pressTravel: 0
    property bool moved: false
    width: 17
    height: 12
    hoverEnabled: enabled
    acceptedButtons: Qt.LeftButton
    preventStealing: true
    activeFocusOnTab: enabled
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    Accessible.role: Accessible.Slider
    Accessible.name: moduleName + " attached rail extension"
    Accessible.description: "Drag the collar down or up. The primary rail stays attached."
    function clamp(value) { return Math.round(Math.max(0,Math.min(travelLimit,value))); }
    function sceneY(mouse) { return mapToItem(null,mouse.x,mouse.y).y; }
    function update(mouse) {
        const dy = sceneY(mouse) - pressY;
        if (!moved && Math.abs(dy) < 5) return;
        moved = true;
        previewTravel = clamp(pressTravel + dy);
    }
    Keys.onDownPressed: requestedTravel = clamp(travel + 8)
    Keys.onUpPressed: requestedTravel = clamp(travel - 8)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            requestedTravel = 0;
            event.accepted = true;
        }
    }
    onPressed: mouse => {
        pressY = sceneY(mouse);
        pressTravel = travel;
        moved = false;
    }
    onPositionChanged: mouse => { if (pressed) update(mouse); }
    onReleased: mouse => {
        update(mouse);
        if (moved) requestedTravel = previewTravel;
        previewTravel = -1;
        moved = false;
    }
    onCanceled: { previewTravel = -1; moved = false; }
    onEnabledChanged: if (!enabled) { previewTravel = -1; moved = false; }
    Rectangle {
        anchors.fill: parent
        radius: 2
        border.color: grip.pressed ? "#c74ec7" : grip.containsMouse ? "#e4aa5a" : "#8b7b93"
        gradient: Gradient {
            GradientStop { position: 0; color: "#908496" }
            GradientStop { position: .36; color: "#554961" }
            GradientStop { position: .7; color: "#403447" }
            GradientStop { position: 1; color: "#231b2d" }
        }
        Column {
            anchors.centerIn: parent
            spacing: 1
            Repeater {
                model: 3
                Rectangle { width: 8; height: 1; color: "#261d31" }
            }
        }
    }
}
