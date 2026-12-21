import QtQuick
import "../components"

Item {
    id: pickup
    required property var media
    required property Item spindle
    required property bool canSeat
    signal seatRequested(var expected)
    readonly property point well: Qt.point(spindle.x + spindle.spindleCenter.x,
        spindle.y + spindle.spindleCenter.y)
    readonly property point rest: Qt.point(width * .22,Math.max(65,height * .46))
    readonly property real looseDiameter: Math.max(28,Math.min(58,width * .30))
    readonly property real snapRadius: Math.max(12,spindle.fullDiameter * .17)
    property var heldReceipt: null
    property point finger: rest
    property bool moved: false
    property real depth: 0
    property var settlingReceipt: null
    readonly property bool landing: !!settlingReceipt
    readonly property real lift: landing ? (1 - depth) * 4 : 4
    property real elapsed: 0
    onCanSeatChanged: if (!canSeat && landing) settlingReceipt = null
    FrameAnimation {
        running: pickup.landing
        onTriggered: {
            // A slow first render must not turn the insertion into a teleport.
            pickup.elapsed = Math.min(.21,pickup.elapsed + Math.min(.034,Math.max(0,frameTime)));
            const t = pickup.elapsed / .21;
            pickup.depth = t * t * (3 - 2 * t);
            if (t < 1) return;
            const receipt = pickup.settlingReceipt;
            if (pickup.canSeat && receipt === pickup.media) pickup.seatRequested(receipt);
            pickup.settlingReceipt = null;
        }
    }
    readonly property bool preview: grip.pressed && moved && inZone(finger)

    function inZone(p) {
        const dx = well.x - p.x, dy = well.y - p.y;
        return canSeat && spindle.visible && heldReceipt && heldReceipt === media
            && dx*dx + dy*dy <= snapRadius * snapRadius;
    }
    function paintPoint(mouse) {
        return grip.mapToItem(pickup,mouse.x,mouse.y);
    }

    Rectangle {
        width: 2 * pickup.snapRadius
        height: width
        x: pickup.well.x - width / 2
        y: pickup.well.y - height / 2
        radius: width / 2
        color: "transparent"
        border.color: "#f277d7"
        opacity: pickup.preview ? 1 : 0
    }
    Rectangle {
        visible: pickup.preview || pickup.landing
        width: looseDisc.width * .98; height: width
        radius: width / 2
        x: pickup.well.x - width / 2; y: pickup.well.y - height / 2 + 3
        color: "transparent"
        border.width: 2
        border.color: Qt.rgba(.06,.025,.08,(.5 - .48 * (pickup.landing ? pickup.depth : 0)))
    }
    MediaFormatIcon {
        id: looseDisc
        readonly property real diameter: (pickup.preview || pickup.landing) ? pickup.spindle.fullDiameter * (1 - .06 * pickup.lift / 4) : pickup.looseDiameter
        readonly property point center: (pickup.preview || pickup.landing) ? Qt.point(pickup.well.x,pickup.well.y - pickup.lift)
            : grip.pressed && pickup.moved ? pickup.finger : pickup.rest
        width: diameter; height: diameter
        x: center.x - width / 2; y: center.y - height / 2
        detailed: true
        fileName: pickup.media?.name ?? ""
        fileSizeBytes: pickup.media?.fileSizeBytes ?? -1
    }
    MouseArea {
        id: grip
        objectName: "mediaDeckOpticalLooseDvdGrip"
        width: pickup.looseDiameter; height: width
        x: pickup.rest.x - width / 2; y: pickup.rest.y - height / 2
        enabled: !pickup.landing
        acceptedButtons: Qt.LeftButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        Accessible.name: "Drag the selected DVD into the Optical spindle"
        onPressed: mouse => {
            pickup.heldReceipt = pickup.media;
            pickup.finger = pickup.paintPoint(mouse);
            pickup.moved = false;
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            pickup.finger = pickup.paintPoint(mouse);
            pickup.moved = true;
        }
        onReleased: mouse => {
            const p = pickup.paintPoint(mouse);
            if (pickup.moved && pickup.inZone(p)) {
                pickup.depth = 0;
                pickup.elapsed = 0;
                pickup.settlingReceipt = pickup.heldReceipt;
            }
            pickup.heldReceipt = null;
            pickup.moved = false;
        }
        onCanceled: {
            pickup.heldReceipt = null;
            pickup.moved = false;
        }
    }
}
