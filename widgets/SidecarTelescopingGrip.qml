import QtQuick

// A session-only, signed two-axis connected rail control. The owner supplies a real painted
// seat and the available travel; this grip never detaches or moves the case.
MediaDeckNameplateGrip {
    id: grip
    required property real travelLimit
    property real minimumTravel: 0
    property real minimumSide: 0
    property bool railDragging: false
    property bool showGripArt: true
    property real activationDistance: 5
    property real sideLimit: 0
    property int sideDirection: 1
    property real requestedSide: 0
    property point previewPose: Qt.point(-1,-1)
    readonly property real side: clampSide(moved ? previewPose.x : requestedSide)
    function clampSide(value) { return Math.round(Math.max(minimumSide,Math.min(sideLimit,value))); }
    property real pressX: 0
    property real pressSide: 0
    property real requestedTravel: 0
    readonly property real travel: clamp(moved ? previewPose.y : requestedTravel)
    property real pressY: 0
    property real pressTravel: 0
    property bool moved: false
    width: 17
    height: 12
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    function clamp(value) { return Math.round(Math.max(minimumTravel,Math.min(travelLimit,value))); }
    function sceneY(mouse) { return mapToItem(null,mouse.x,mouse.y).y; }
    function sceneX(mouse) { return mapToItem(null,mouse.x,mouse.y).x; }
    function updateAt(point) {
        if (!railDragging) return;
        const dy=point.y-pressY;
        const dx=(sideLimit>0 || minimumSide<0) ? (point.x-pressX)*sideDirection:0;
        if (!moved && Math.hypot(dx,dy)<activationDistance) return;
        const pose=Qt.point(clampSide(pressSide+dx),clamp(pressTravel+dy));
        if (previewPose!==pose) previewPose=pose;
        moved=true;
    }
    function update(mouse) { updateAt(Qt.point(sceneX(mouse),sceneY(mouse))); }
    Keys.onDownPressed: requestedTravel = clamp(travel + 8)
    Keys.onUpPressed: requestedTravel = clamp(travel - 8)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            requestedSide = 0;
            requestedTravel = 0;
            event.accepted = true;
        }
    }
    Keys.onLeftPressed: requestedSide = clampSide(side - 8 * sideDirection)
    Keys.onRightPressed: requestedSide = clampSide(side + 8 * sideDirection)
    function beginAt(point) {
        if (railDragging || !enabled) return false;
        pressX=point.x; pressSide=side; pressY=point.y; pressTravel=travel;
        moved=false; railDragging=true; return true;
    }
    function beginDrag(mouse) { return beginAt(Qt.point(sceneX(mouse),sceneY(mouse))); }
    onPositionChanged: mouse => { if (pressed) update(mouse); }
    function finishAt(point) {
        if (!railDragging) return;
        updateAt(point);
        if (moved) { requestedTravel=previewPose.y; requestedSide=previewPose.x; }
        moved=false; previewPose=Qt.point(-1,-1); railDragging=false;
    }
    function finishDrag(mouse) { finishAt(Qt.point(sceneX(mouse),sceneY(mouse))); }
    function cancelDrag() { moved=false; previewTravel=-1; previewSide=-1; railDragging=false; }
    onPressed: mouse => { if (!beginDrag(mouse)) mouse.accepted=false; }
    onReleased: mouse => finishDrag(mouse)
    onCanceled: cancelDrag()
    onEnabledChanged: if (!enabled) cancelDrag()
    Rectangle {
        visible: grip.showGripArt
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
