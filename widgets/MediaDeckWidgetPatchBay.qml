import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// A visual bay for ordinary widgets. No service, device, or audio authority.
PanelWindow {
    id: bay
    required property string widgetId
    required property var sourceScreen
    required property bool hostVisible
    required property rect face
    property bool speakerOutput: false
    property bool usbC: false
    property var deckWindow: null
    property real topReservation: 0
    property rect launcherFace: Qt.rect(0, 0, 0, 0)
    property var launcherScreen: null
    readonly property bool launcherVisible: !hostVisible && deckWindow?.menuOpen === true
        && !!launcherScreen && launcherScreen === deckWindow?.screen
        && launcherFace.width >= 14 && launcherFace.height >= 12
    readonly property var paintScreen: launcherVisible ? launcherScreen : sourceScreen
    readonly property point launcherRetreat: {
        const face = launcherFace;
        const mouth = Cord.launcherMouth(face, {x: face.x + face.width / 2,
            y: face.y + face.height}, launcherScreen, true);
        return mouth ? Qt.point(mouth.point.x, mouth.point.y) : Qt.point(-1, -1);
    }

    // Position only from the host's actual face. Do not grow, move or add
    // input to its panel. Near an output boundary, use the other side.
    readonly property rect chassis: Qt.rect(face.x, face.y + topReservation, face.width, face.height)
    readonly property real componentScale: sourceScreen === deckWindow?.screen
        ? (deckWindow.sharedJackScale ?? JackDimensions.normalScale) : JackDimensions.normalScale
    readonly property real cableLength: JackDimensions.barrelLength * componentScale
    readonly property real cableWidth: JackDimensions.barrelSpan * componentScale
    readonly property real speakerWidth: deckWindow?.speakerModuleWidth ?? 38
    readonly property real speakerHeight: deckWindow?.speakerModuleHeight ?? 42
    readonly property real neededDepth: (speakerOutput ? Math.max(cableLength, speakerHeight) : cableLength)
    readonly property real edgeRoomLeft: chassis.x
    readonly property real edgeRoomRight: (sourceScreen?.width ?? 0) - chassis.x - chassis.width
    readonly property int side: edgeRoomRight >= neededDepth + 30 ? 1 : -1
    readonly property real edgeRoom: side > 0 ? edgeRoomRight : edgeRoomLeft
    readonly property bool shown: hostVisible && !!sourceScreen && chassis.width > 0
        && chassis.height >= 118 && edgeRoom >= neededDepth + 12
    readonly property real wall: side > 0 ? chassis.x + chassis.width : chassis.x
    readonly property real micY: chassis.y + Math.round(chassis.height * .63) - 24
    readonly property real outY: micY + 46
    readonly property point looseSeat: Qt.point(wall + side * Math.min(edgeRoom - cableLength - 4, cableLength + 10),
        Math.min((sourceScreen?.height ?? 0) - 12, outY + 36))
    readonly property var registry: paintScreen && paintScreen === deckWindow?.screen
        ? deckWindow.patchRegistry : null
    function withRetreat(row) {
        return Object.assign({}, row, {retreatPoint: launcherRetreat, retreatAxis: Qt.point(0, 1)});
    }
    readonly property var socketRows: [withRetreat(micSocket.row), withRetreat(outSocket.row)]
    property Item capturedHead: null

    screen: paintScreen
    visible: shown || launcherVisible
    anchors { top:true; left:true; bottom:true; right:true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadInputRegion { head: microphone }
        HeadInputRegion { head: output }
        HeadInputRegion { head: tail }
    }

    component HeadInputRegion: Region {
        required property Item head
        x: Math.floor(head.x)
        y: Math.floor(head.y)
        width: head.enabled && head.visible ? Math.ceil(head.width) : 0
        height: head.enabled && head.visible ? Math.ceil(head.height) : 0
        intersection: Intersection.Combine
    }

    component PortCollar: MediaDeckJackSocket {
        id: wallPort
        required property string engraving
        required property real centerY
        portScale: bay.componentScale
        x: bay.side > 0 ? bay.wall - 1 : bay.wall + 1 - width
        y: centerY - height / 2
        visible: bay.shown
        transform: Scale { origin.x: wallPort.width / 2; xScale: bay.side }
        Accessible.role: Accessible.Graphic
        Accessible.name: bay.widgetId + " " + engraving + ", visual only"
    }
    PortCollar { id: micCollar; objectName: bay.widgetId + "PatchMicInCollar"; engraving: "MIC IN"; centerY: bay.micY }
    PortCollar { id: outCollar; objectName: bay.widgetId + "PatchOutCollar"; engraving: "OUT"; centerY: bay.outY }

    // The digital receptacle has no analog registry row or hit region.
    Image {
        objectName: bay.widgetId + "PatchUsbCSocket"
        readonly property real scaleFactor: bay.deckWindow?.baseJackScale ?? JackDimensions.normalScale
        width: Math.max(15, 33 * scaleFactor)
        height: Math.max(3.6, 8.1 * scaleFactor)
        x: bay.wall + bay.side * (height / 2 - 1) - width / 2
        y: bay.outY + 46 - height / 2
        rotation: bay.side * 90
        visible: bay.usbC && bay.shown && y + height / 2 + width / 2 <= bay.chassis.y + bay.chassis.height
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        Accessible.role: Accessible.Graphic
        Accessible.name: bay.widgetId + " USB-C receptacle (visual only)"
    }

    function anchorAt(y) { return Qt.point(wall + side * (JackDimensions.collarDepth * componentScale / 2 - 1),y); }
    function lipAt(y) {
        const collar = y === micY ? micCollar : outCollar;
        return Qt.point(wall + side * (collar.width - collar.paintedLeftLip - 1), y);
    }
    MediaDeckExternalPatchSocket {
        id: micSocket
        socketId: bay.widgetId + ":mic-in"
        anchor: bay.anchorAt(bay.micY); paintedLip: bay.lipAt(bay.micY)
        angle: -90 * bay.side; role: "in"; available: bay.shown && !!bay.registry
        homePlug: microphone.plugId; occupant: microphone.parked ? "" : homePlug
    }
    MediaDeckExternalPatchSocket {
        id: outSocket
        socketId: bay.widgetId + ":out"
        anchor: bay.anchorAt(bay.outY); paintedLip: bay.lipAt(bay.outY)
        angle: -90 * bay.side; role: "out"; available: bay.shown && !!bay.registry
        homePlug: output.plugId; occupant: output.parked ? "" : homePlug
        speakerClear: bay.speakerOutput
    }

    readonly property var cord: {
        if (speakerOutput) return null;
        if (!launcherVisible)
            return output.visible && tail.visible ? Cord.solve(output.neck, output.axis, tail.neck, tail.axis) : null;
        if (output.visible && tail.visible)
            return Cord.solve(output.neck, output.axis, tail.neck, tail.axis);
        const seated = output.visible ? output : tail.visible ? tail : null;
        if (!seated) return Cord.launcherTail(launcherFace, launcherScreen);
        const mouth = Cord.launcherMouth(launcherFace, seated.neck, launcherScreen);
        return mouth ? Cord.solve(mouth.point, mouth.outward, seated.neck, seated.axis) : null;
    }
    MediaDeckRubberLead {
        objectName: bay.widgetId + "PatchLooseCord"
        z: -1
        readonly property var crop: Cord.bounds(bay.cord, 6)
        x:crop.x; y:crop.y; width:crop.width; height:crop.height
        run: Cord.svg(bay.cord, x, y)
        startScale: bay.componentScale; endScale: startScale
        heldEnd: output.pulled ? 1 : tail.pulled ? -1 : 0
        startGlow: output.pulled ? Colors.magenta : "transparent"
        endGlow: tail.pulled ? Colors.magenta : "transparent"
    }
    PatchHead {
        id: microphone
        objectName: bay.widgetId + "PatchMicGrip"
        plugId: bay.widgetId + ":mic"
        homeRow: micSocket.row
        fallbackSeat: bay.lipAt(bay.micY)
        fallbackAngle: -90 * bay.side
        microphone: true
        Accessible.name: bay.widgetId + " detachable microphone, visual only"
    }
    PatchHead {
        id: output
        objectName: bay.widgetId + "PatchOutputGrip"
        plugId: bay.widgetId + (bay.speakerOutput ? ":speaker" : ":out-plug")
        homeRow: outSocket.row
        fallbackSeat: bay.lipAt(bay.outY)
        fallbackAngle: -90 * bay.side
        speaker: bay.speakerOutput
        Accessible.name: bay.widgetId + (speaker ? " detachable speaker, visual only" : " removable output cord plug")
    }
    PatchHead {
        id: tail
        objectName: bay.widgetId + "PatchFreeEndGrip"
        plugId: bay.widgetId + ":loose-end"
        available: !bay.speakerOutput
        fallbackSeat: bay.looseSeat
        fallbackAngle: 180
        Accessible.name: bay.widgetId + " loose unassigned cord end"
    }

    component PatchHead: MediaDeckJackPullArea {
        id: head
        required property string plugId
        required property point fallbackSeat
        required property real fallbackAngle
        property var homeRow: null
        property bool microphone: false
        property bool speaker: false
        property bool available: true
        readonly property string fitKind: speaker ? "speaker" : microphone ? "mic" : "cable"
        property bool parked: false
        property point parkedSeat
        property point pulledSeat
        property point pressSeat
        property var magnet: null
        readonly property bool hasForeignSeat: !!(bay.registry?.hasFit?.(plugId)
            ?? bay.registry?.reservations?.[plugId])
        readonly property var foreign: bay.registry?.liveFit?.(plugId) ?? bay.registry?.fitted(plugId)
        readonly property bool attached: !parked && !!homeRow
        readonly property var seated: foreign?.visible ? foreign : attached ? homeRow : null
        readonly property point base: seated ? contact(seated) : parked ? parkedSeat : fallbackSeat
        readonly property real angle: pulled ? magnet?.angle ?? fallbackAngle : seated?.angle ?? fallbackAngle
        readonly property point tip: pulled ? magnet ? contact(magnet) : pulledSeat : base
        readonly property point axis: direction(angle)
        readonly property point neck: Qt.point(tip.x + axis.x * (JackDimensions.barrelLength - 5) * bay.componentScale,
            tip.y + axis.y * (JackDimensions.barrelLength - 5) * bay.componentScale)
        readonly property bool horizontal: Math.abs(angle) === 90
        readonly property real length: speaker ? bay.speakerHeight : (microphone ? 35 : JackDimensions.barrelLength) * bay.componentScale
        readonly property real diameter: speaker ? bay.speakerWidth : (microphone ? 24 : JackDimensions.barrelSpan) * bay.componentScale
        readonly property bool tipVisible: pulled ? !magnet : !seated
        function direction(a) {
            const r = a * Math.PI / 180;
            return Qt.point(-Math.sin(r),Math.cos(r));
        }
        function contact(row) {
            return bay.registry?.fittedSeat(row,bay.componentScale,speaker)
                ?? Qt.point(row.jointPoint.x - direction(row.angle).x * (speaker ? 0 : 6 * bay.componentScale),
                    row.jointPoint.y - direction(row.angle).y * (speaker ? 0 : 6 * bay.componentScale));
        }
        readonly property real baseAngle: seated?.angle ?? fallbackAngle
        width: Math.abs(baseAngle) === 90 ? length : diameter
        height: Math.abs(baseAngle) === 90 ? diameter : length
        x: base.x - (baseAngle === 90 ? length : baseAngle === -90 ? 0 : diameter / 2)
        y: base.y - (Math.abs(baseAngle) === 90 ? diameter / 2 : Math.abs(baseAngle) === 180 ? length : 0)
        visible: available && (bay.shown && (!hasForeignSeat || foreign?.visible || pulled)
            || bay.launcherVisible && !microphone && !speaker && !!foreign?.visible)
        enabled: bay.shown && visible
        pickupAllowed: bay.capturedHead === null
        pointerSpace: bay.contentItem
        onPullArmed: {
            bay.capturedHead = head;
            pressSeat = base; pulledSeat = base; magnet = null;
        }
        onPullMoved: delta => {
            pulledSeat = Qt.point(Math.max(5,Math.min(bay.sourceScreen.width - 5,pressSeat.x + delta.x)),
                Math.max(5,Math.min(bay.sourceScreen.height - 5,pressSeat.y + delta.y)));
            const away = Math.hypot(pulledSeat.x - pressSeat.x,pulledSeat.y - pressSeat.y) > 11;
            magnet = away ? bay.registry?.nearest(plugId,pulledSeat,pulledSeat,13,
                fitKind) ?? null : null;
        }
        onPullEnded: (position,dropped) => {
            if (bay.capturedHead === head) bay.capturedHead = null;
            if (!dropped) { magnet = null; return; }
            const back = homeRow && !(bay.registry?.reservedBy(homeRow.id) || "")
                && Math.hypot(pulledSeat.x - homeRow.point.x,pulledSeat.y - homeRow.point.y) <= 13;
            if (!(magnet && bay.registry?.attach(plugId,magnet.id,fitKind)))
                bay.registry?.detach(plugId);
            parked = !back;
            parkedSeat = pulledSeat;
            magnet = null;
        }

        Item {
            id: headArt
            objectName: head.objectName + "Art"
            width: head.speaker ? bay.speakerWidth : head.microphone ? 24 : JackDimensions.barrelSpan
            height: head.speaker ? bay.speakerHeight : head.microphone ? 35 : JackDimensions.barrelLength
            x: head.tip.x - head.x - width / 2
            y: head.tip.y - head.y
            transform: [
                Scale { origin.x: headArt.width / 2; origin.y: 0; xScale: head.speaker ? 1 : bay.componentScale; yScale: xScale },
                Rotation { origin.x: headArt.width / 2; origin.y: 0; angle: head.angle }
            ]
            MediaDeckJackContactPin {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: head.tipVisible
            }
            MediaDeckJackBarrel { anchors.fill: parent; visible: !head.microphone && !head.speaker }
            MediaDeckJackAccent {
                anchors.fill: parent
                visible: !head.microphone && !head.speaker && head.pressed
                pressedPaint: true
            }
            MediaDeckDetachableSpeakerHousing {
                anchors.fill: parent
                fittedNeck: !head.tipVisible
                visible: head.speaker
            }
            MediaDeckDetachableMicHousing {
                anchors.fill: parent
                visible: head.microphone
                held: head.pressed
                objectName: bay.widgetId + "PatchMicrophoneGrille"
            }
        }
    }
}
