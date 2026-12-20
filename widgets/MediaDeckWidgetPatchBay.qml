import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// A visual bay for ordinary widgets. No service, device, or audio authority.
PanelWindow {
    id: bay
    // One analog cord per bay; keep its mode as heads move or the host tucks.
    property string channelMode: "stereo"
    property bool detachedCord: false
    property bool detachedMicrophone: false
    readonly property bool detachedHardware: detachedCord || detachedMicrophone
    property bool inlineSwitchEnabled: true
    property point detachedA: Qt.point(0, 0)
    property point detachedB: Qt.point(0, 0)
    required property string widgetId
    required property var sourceScreen
    required property bool hostVisible
    required property rect face
    property bool speakerOutput: false
    property bool separateSpeaker: false
    readonly property real speakerY: micY - 46
    readonly property bool separateSpeakerShown: separateSpeaker && shown && speakerY - speakerWidth / 2 >= chassis.y
    property bool usbCSideMount: false
    property var deckWindow: null
    property real topReservation: 0
    property bool usbCEnabled: false
    readonly property bool usbCTop: chassis.y >= usbCReceptacle.height - .15
    readonly property bool usbCVisible: usbCEnabled && hostVisible && !!sourceScreen
        && chassis.width >= 96 && (usbCSideMount
            ? shown && outY + 46 + usbCReceptacle.width / 2 <= chassis.y + chassis.height
            : usbCTop || chassis.y + chassis.height + usbCReceptacle.height <= sourceScreen.height)
    readonly property int usbCAngle: usbCSideMount ? -90 * side : usbCTop ? 180 : 0
    readonly property point usbCAnchor: !usbCVisible ? Qt.point(-1, -1) : usbCSideMount
        ? Qt.point(usbCReceptacle.x + usbCReceptacle.width / 2 + side * usbCReceptacle.height / 2,
                   usbCReceptacle.y + usbCReceptacle.height / 2)
        : Qt.point(usbCReceptacle.x + usbCReceptacle.width / 2,
                   usbCReceptacle.y + (usbCTop ? 0 : usbCReceptacle.height))
    property bool bottomLeftOutput: false
    property rect launcherFace: Qt.rect(0, 0, 0, 0)
    property var launcherScreen: null
    readonly property bool launcherOnDeckScreen: !!launcherScreen && launcherScreen === deckWindow?.screen
        && launcherFace.width >= 14 && launcherFace.height >= 12
    readonly property bool launcherVisible: !hostVisible && launcherOnDeckScreen
        && (deckWindow?.menuOpen === true
            || tail.lastOpenLooseContact?.screen === launcherScreen || tail.hasForeignSeat
            || (capturedHead?.pulled && capturedHead.launcherHandle))
    readonly property var currentDisplay: hostVisible ? sourceScreen
        : (launcherScreen === deckWindow?.screen ? launcherScreen : null) ?? sourceScreen
    property var lastDisplay: null
    onCurrentDisplayChanged: if (currentDisplay) lastDisplay = currentDisplay
    readonly property var paintScreen: currentDisplay
        ?? (lastDisplay === deckWindow?.screen ? lastDisplay : null)
    function onPaintScreen(point) {
        return !!paintScreen && !!point && Number.isFinite(point.x) && Number.isFinite(point.y)
            && point.x >= 0 && point.y >= 0 && point.x < paintScreen.width && point.y < paintScreen.height;
    }
    readonly property bool launcherCordFromTop: widgetId === "cherry"
    readonly property var idleLauncherMouth: launcherOnDeckScreen
        ? Cord.launcherMouth(launcherFace, null, launcherScreen, launcherCordFromTop ? "top" : "") : null
    readonly property point launcherCordAxis: idleLauncherMouth
        ? Qt.point(idleLauncherMouth.outward.x, idleLauncherMouth.outward.y) : Qt.point(0, 1)
    readonly property point launcherRetreat: idleLauncherMouth
        ? Qt.point(idleLauncherMouth.point.x, idleLauncherMouth.point.y) : Qt.point(-1, -1)

    // Position only from the host's actual face. Do not grow, move or add
    // input to its panel. Near an output boundary, use the other side.
    readonly property rect chassis: Qt.rect(face.x, face.y + topReservation, face.width, face.height)
    readonly property real componentScale: sourceScreen === deckWindow?.screen
        ? (deckWindow.sharedJackScale ?? JackDimensions.normalScale) : JackDimensions.normalScale
    readonly property real cableLength: JackDimensions.barrelLength * componentScale
    readonly property real cableWidth: JackDimensions.barrelSpan * componentScale
    readonly property real speakerWidth: deckWindow?.speakerModuleWidth ?? 38
    readonly property real speakerHeight: deckWindow?.speakerModuleHeight ?? 42
    readonly property real neededDepth: (speakerOutput || separateSpeaker ? Math.max(cableLength, speakerHeight) : cableLength)
    readonly property real edgeRoomLeft: chassis.x
    readonly property real edgeRoomRight: (sourceScreen?.width ?? 0) - chassis.x - chassis.width
    readonly property int side: edgeRoomRight >= neededDepth + 30 ? 1 : -1
    readonly property real edgeRoom: side > 0 ? edgeRoomRight : edgeRoomLeft
    readonly property bool shown: hostVisible && !!sourceScreen && (detachedHardware || chassis.width > 0
        && chassis.height >= 118 && edgeRoom >= neededDepth + 12)
    readonly property real wall: side > 0 ? chassis.x + chassis.width : chassis.x
    readonly property real micY: chassis.y + Math.round(chassis.height * .63) - 24
    readonly property real outY: bottomLeftOutput && !outFacesDown && outOnLeft
        ? chassis.y + chassis.height - 18 : micY + 46
    readonly property real outBottom: chassis.y + chassis.height
    readonly property real outBottomX: chassis.x + Math.min(33, chassis.width / 3)
    readonly property bool outFacesDown: bottomLeftOutput && !!sourceScreen
        && sourceScreen.height - outBottom >= neededDepth + 12
    readonly property bool outOnLeft: bottomLeftOutput && !outFacesDown
        && edgeRoomLeft >= neededDepth + 12
    readonly property int outSide: outOnLeft ? -1 : side
    readonly property real outWall: outSide < 0 ? chassis.x : chassis.x + chassis.width
    readonly property real outAngle: outFacesDown ? 0 : -90 * outSide
    readonly property point outAnchor: outFacesDown
        ? Qt.point(outBottomX, outBottom + JackDimensions.collarDepth * componentScale / 2 - 1)
        : Qt.point(outWall + outSide * (JackDimensions.collarDepth * componentScale / 2 - 1), outY)
    readonly property point outLip: outFacesDown
        ? Qt.point(outBottomX, outBottom + outCollar.width - outCollar.paintedLeftLip - 1)
        : Qt.point(outWall + outSide * (outCollar.width - outCollar.paintedLeftLip - 1), outY)
    readonly property point looseSeat: outFacesDown
        ? Qt.point(outBottomX + 24, Math.min(sourceScreen.height - 5, outBottom + cableLength + 9))
        : outOnLeft ? Qt.point(Math.max(cableLength + 4, outWall - cableLength - 10), outY)
        : Qt.point(wall + side * Math.min(edgeRoom - cableLength - 4, cableLength + 10),
        Math.min((sourceScreen?.height ?? 0) - 12, outY + 36))
    readonly property var registry: paintScreen && paintScreen === deckWindow?.screen
        ? deckWindow.patchRegistry : null
    function withRetreat(row) {
        const adoptable = !hostVisible && launcherOnDeckScreen && launcherRetreat.x >= 0;
        return Object.assign({}, row, {retreatPoint: launcherRetreat, retreatAxis: launcherCordAxis,
            closedLauncherOwner: adoptable ? widgetId : "",
            closedLauncherRect: adoptable ? launcherFace : null});
    }
    readonly property var socketRows: detachedHardware ? [] : [withRetreat(micSocket.row), withRetreat(outSocket.row)].concat(separateSpeaker ? [withRetreat(speakerSocket.row)] : [])
    property Item capturedHead: null
    // Unpaired displays can steer in exactly the same way without a drop registry.
    MediaDeckVisualPatchRegistry { id: standaloneMotion }

    screen: paintScreen
    visible: !!paintScreen && (shown || launcherVisible || !!cord || usbCVisible)
    anchors { top:true; left:true; bottom:true; right:true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadInputRegion { head: microphone }
        HeadInputRegion { head: output }
        HeadInputRegion { head: separateSpeakerHead }
        HeadInputRegion { head: tail }
        Region {
            readonly property rect hit: modeSwitch.pointerBounds
            x: Math.floor(hit.x)
            y: Math.floor(hit.y)
            width: Math.ceil(hit.width)
            height: Math.ceil(hit.height)
            intersection: Intersection.Combine
        }
    }

    Image {
        id: usbCReceptacle
        objectName: bay.widgetId + "PatchUsbCSocket"
        visible: bay.usbCVisible
        width: bay.sourceScreen === bay.deckWindow?.screen
            ? (bay.deckWindow.usbReceptacleWidth ?? 26.4) : 26.4
        height: bay.sourceScreen === bay.deckWindow?.screen
            ? (bay.deckWindow.usbReceptacleHeight ?? 6.48) : 6.48
        x: bay.usbCSideMount ? bay.wall + bay.side * (height / 2 - 1) - width / 2
            : bay.chassis.x + bay.chassis.width - 35 - width
        y: bay.usbCSideMount ? bay.outY + 46 - height / 2
            : bay.usbCTop ? bay.chassis.y - height + .15 : bay.chassis.y + bay.chassis.height - .15
        rotation: bay.usbCSideMount ? bay.side * 90 : bay.usbCTop ? 0 : 180
        source: visible ? "../assets/icons/hifi-usbc-receptacle.svg" : ""
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        Accessible.role: Accessible.Graphic
        Accessible.name: bay.widgetId + " USB-C receptacle (visual only)"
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
        visible: bay.shown && !bay.detachedHardware
        transform: Scale { origin.x: wallPort.width / 2; xScale: bay.side }
        Accessible.role: Accessible.Graphic
        Accessible.name: bay.widgetId + " " + engraving + ", visual only"
    }
    PortCollar { id: micCollar; objectName: bay.widgetId + "PatchMicInCollar"; engraving: "MIC IN"; centerY: bay.micY }
    MediaDeckJackSocket {
        id: outCollar
        objectName: bay.widgetId + "PatchOutCollar"
        portScale: bay.componentScale
        x: bay.outFacesDown ? bay.outBottomX - width / 2
            : bay.outSide > 0 ? bay.outWall - 1 : bay.outWall + 1 - width
        y: bay.outFacesDown ? bay.outBottom + width / 2 - 1 - height / 2 : bay.outY - height / 2
        rotation: bay.outFacesDown ? -90 : 0
        transform: Scale { origin.x: outCollar.width / 2; xScale: bay.outFacesDown ? 1 : bay.outSide }
        visible: bay.shown && !bay.detachedMicrophone
        Accessible.role: Accessible.Graphic
        Accessible.name: bay.widgetId + " OUT, visual only"
    }

    PortCollar {
        id: speakerCollar
        objectName: bay.widgetId + "PatchSpeakerCollar"
        engraving: "SPEAKER"
        centerY: bay.speakerY
        visible: bay.separateSpeakerShown
    }
    readonly property point separateSpeakerLip: Qt.point(wall + side *
        (speakerCollar.width - speakerCollar.paintedLeftLip - 1), speakerY)
    MediaDeckExternalPatchSocket {
        id: speakerSocket
        socketId: bay.widgetId + ":speaker-out"
        anchor: bay.anchorAt(bay.speakerY)
        paintedLip: bay.separateSpeakerLip
        angle: -90 * bay.side
        role: "out"
        available: bay.separateSpeakerShown && !!bay.registry
        homePlug: separateSpeakerHead.plugId
        occupant: separateSpeakerHead.parked ? "" : homePlug
        speakerClear: true
    }
    PatchHead {
        id: separateSpeakerHead
        objectName: bay.widgetId + "PatchSpeakerGrip"
        plugId: bay.widgetId + ":speaker"
        homeRow: speakerSocket.row
        fallbackSeat: bay.separateSpeakerLip
        fallbackAngle: -90 * bay.side
        speaker: true
        available: bay.separateSpeakerShown
        Accessible.name: bay.widgetId + " detachable speaker, visual only"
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
        anchor: bay.outAnchor; paintedLip: bay.outLip
        angle: bay.outAngle; role: "out"; available: bay.shown && !!bay.registry
        homePlug: output.plugId; occupant: output.parked ? "" : homePlug
        speakerClear: bay.speakerOutput
    }

    readonly property var launcherTail: launcherVisible ? Cord.launcherTail(launcherFace, launcherScreen, launcherCordFromTop) : null
    readonly property bool launcherFreeHead: !!launcherTail && output.attached
        && !tail.hasForeignSeat && !tail.parked
    // Hidden geometry is presentation only; reservations survive this layer.
    readonly property bool cordRetained: !!paintScreen && (shown || launcherVisible
        || output.parkedHere || tail.parkedHere || output.hasForeignSeat || tail.hasForeignSeat)
    function markUnknown(known) {
        return Cord.unknownEnd(known.point, paintScreen?.width, paintScreen?.height);
    }
    readonly property var cord: {
        if (speakerOutput || detachedMicrophone || !paintScreen) return null;
        let first = output.cordEnd, second = tail.cordEnd;
        if (!hostVisible && output.attached && !output.pressed && !output.pulled && second && launcherOnDeckScreen) {
            const mouth = Cord.launcherMouth(launcherFace, second.point, launcherScreen,
                launcherCordFromTop ? "top" : "");
            if (mouth) first = {point: mouth.point, axis: mouth.outward};
        }
        if (!cordRetained && (!onPaintScreen(first?.point) || !onPaintScreen(second?.point))) return null;
        // A missing coordinate gets a short loose-looking end next to the
        // known end, never a different device or an interactive fake jack.
        if (!first && second && (output.isSeated || output.parkedHere || tail.parkedHere)) first = markUnknown(second);
        if (!second && first && (tail.isSeated || tail.parkedHere || output.parkedHere)) second = markUnknown(first);
        return first && second ? Cord.solve(first.point, first.axis, second.point, second.axis) : null;
    }
    MediaDeckRubberLead {
        objectName: bay.widgetId + "PatchLooseCord"
        cordsVisible: bay.deckWindow?.cordsVisible !== false
        z: -1
        readonly property var crop: Cord.bounds(bay.cord, 6)
        x:crop.x; y:crop.y; width:crop.width; height:crop.height
        run: Cord.svg(bay.cord, x, y)
        startScale: bay.componentScale; endScale: startScale
        heldEnd: output.pulled ? 1 : tail.pulled ? -1 : 0
        startGlow: output.pulled ? Colors.magenta : "transparent"
        endGlow: tail.pulled ? Colors.magenta : "transparent"
    }
    MediaDeckInlineMode {
        id: modeSwitch
        objectName: bay.widgetId + "PatchCordChannelMode"
        route: bay.cord
        exposed: bay.inlineSwitchEnabled && bay.shown && !bay.launcherVisible && !bay.speakerOutput
            && !bay.capturedHead
            && !output.pulled && !tail.pulled && !output.pressed && !tail.pressed
        occluder: bay.chassis
        outputSize: Qt.size(bay.sourceScreen?.width ?? 0, bay.sourceScreen?.height ?? 0)
        channelMode: bay.channelMode
        onSwitchRequested: mode => bay.channelMode = mode
    }
    PatchHead {
        id: microphone
        objectName: bay.widgetId + "PatchMicGrip"
        plugId: bay.widgetId + ":mic"
        homeRow: bay.detachedMicrophone ? null : micSocket.row
        fallbackSeat: bay.detachedMicrophone ? bay.detachedA : bay.lipAt(bay.micY)
        fallbackAngle: bay.detachedMicrophone ? 0 : -90 * bay.side
        microphone: true
        available: !bay.detachedCord
        Accessible.name: bay.widgetId + " detachable microphone, visual only"
    }
    PatchHead {
        id: output
        objectName: bay.widgetId + "PatchOutputGrip"
        plugId: bay.widgetId + (bay.speakerOutput ? ":speaker" : ":out-plug")
        homeRow: bay.detachedCord ? null : outSocket.row
        fallbackSeat: bay.detachedCord ? bay.detachedA : bay.outLip
        fallbackAngle: bay.detachedCord ? 0 : bay.outAngle
        speaker: bay.speakerOutput
        available: !bay.detachedMicrophone
        Accessible.name: bay.widgetId + (speaker ? " detachable speaker, visual only" : " removable output cord plug")
    }
    PatchHead {
        id: tail
        objectName: bay.widgetId + "PatchFreeEndGrip"
        plugId: bay.widgetId + ":loose-end"
        available: !bay.speakerOutput && !bay.detachedMicrophone
        fallbackSeat: bay.detachedCord ? bay.detachedB : bay.looseSeat
        fallbackAngle: bay.detachedCord ? 0 : 180
        launcherHandle: !bay.detachedCord
        Accessible.name: bay.widgetId + " loose unassigned cord end"
    }

    component PatchHead: MediaDeckJackPullArea {
        id: head
        z: pressed || pulled ? 3 : 0
        required property string plugId
        required property point fallbackSeat
        required property real fallbackAngle
        property var homeRow: null
        property bool microphone: false
        property bool speaker: false
        property bool available: true
        readonly property string fitKind: speaker ? "speaker" : microphone ? "mic" : "cable"
        property bool launcherHandle: false
        readonly property bool onLauncher: launcherHandle && bay.launcherFreeHead
        property bool movedAtLauncher: false
        property point launcherParkedSeat
        onOnLauncherChanged: if (!onLauncher) movedAtLauncher = false
        readonly property real launcherAngle: bay.launcherTail
            ? Math.atan2(bay.launcherTail.b.x - bay.launcherTail.c3.x,
                         bay.launcherTail.c3.y - bay.launcherTail.b.y) * 180 / Math.PI : 180
        readonly property point launcherSeat: {
            if (movedAtLauncher) return launcherParkedSeat;
            if (!bay.launcherTail) return fallbackSeat;
            const d = direction(launcherAngle);
            const neck = bay.launcherTail.b;
            const depth = (JackDimensions.barrelLength - 5) * bay.componentScale;
            return Qt.point(neck.x - d.x * depth, neck.y - d.y * depth);
        }
        property bool parked: false
        MediaDeckCordGrip { id: lifecycle }
        readonly property var park: lifecycle.parkedOn(plugId, bay.paintScreen)
        readonly property point parkedSeat: park?.tip ?? fallbackSeat
        readonly property real parkedAngle: park?.angle ?? fallbackAngle
        readonly property bool parkedHere: parked && !!park && bay.onPaintScreen(parkedSeat)
        property point pulledSeat
        property point pressSeat
        readonly property var magnet: lifecycle.candidate
        property point previousGrabContact
        property bool havePreviousGrabContact: false
        property bool sweptMagnet: false
        property var homePreview: null
        property point handPointer
        readonly property var tracker: bay.registry ?? standaloneMotion
        readonly property real neckDepth: (JackDimensions.barrelLength - 1) * bay.componentScale
        readonly property bool hasForeignSeat: !!(bay.registry?.hasFit?.(plugId)
            ?? bay.registry?.reservations?.[plugId])
        readonly property var foreign: bay.registry?.liveFit?.(plugId) ?? bay.registry?.fitted(plugId)
        readonly property bool attached: !hasForeignSeat && !parked && !!homeRow
            && !(bay.registry?.reservedBy(homeRow.id) || "")
        readonly property var seated: (foreign?.visible ? foreign : null) ?? (attached && bay.shown ? homeRow : null)
        readonly property string socketIdentity: hasForeignSeat ? (bay.registry?.reservations?.[plugId] ?? "")
            : attached ? homeRow.id : ""
        readonly property bool isSeated: socketIdentity !== ""
        readonly property var verifiedContact: {
            if (!socketIdentity || !bay.paintScreen) return null;
            const retreat = hasForeignSeat ? bay.registry?.retreatFor?.(plugId)
                : !bay.hostVisible && bay.launcherRetreat.x >= 0
                    ? {point: bay.launcherRetreat, axis: bay.launcherCordAxis} : null;
            const socket = seated;
            const d = socket ? direction(socket.angle) : null;
            const p = socket ? contact(socket) : null;
            const pose = socket ? {point: Qt.point(p.x + d.x * (JackDimensions.barrelLength - 5) * bay.componentScale,
                p.y + d.y * (JackDimensions.barrelLength - 5) * bay.componentScale), axis: d} : retreat;
            return bay.onPaintScreen(pose?.point)
                ? {id: socketIdentity, screen: bay.paintScreen, point: pose.point, axis: pose.axis} : null;
        }
        // Only a head actually observed outside an opened host may be
        // picked again through its dock after both panels close.
        property var lastOpenLooseContact: null
        readonly property var openLooseContact: bay.hostVisible && geometricallyExposed && !socketIdentity
            && !pulled && bay.onPaintScreen(neck) ? {screen: bay.paintScreen, point: neck, axis} : null
        onOpenLooseContactChanged: if (openLooseContact) lastOpenLooseContact = openLooseContact
        property var lastContact: null
        onVerifiedContactChanged: if (verifiedContact) lastContact = verifiedContact
        onSocketIdentityChanged: {
            if (lastContact?.id !== socketIdentity) lastContact = null;
            if (socketIdentity) lastOpenLooseContact = null;
        }
        readonly property var cordEnd: lifecycle.endpoint(
            (geometricallyExposed || foreign?.visible) && bay.onPaintScreen(neck), {point: neck, axis},
            verifiedContact ?? (socketIdentity && lastContact?.id === socketIdentity
                && lastContact.screen === bay.paintScreen && bay.onPaintScreen(lastContact.point) ? lastContact
                    : !socketIdentity && lastOpenLooseContact?.screen === bay.paintScreen
                    && bay.onPaintScreen(lastOpenLooseContact.point) ? lastOpenLooseContact : null))
        readonly property point base: seated ? contact(seated) : parkedHere ? parkedSeat
            : onLauncher ? launcherSeat : parked ? parkedSeat : fallbackSeat
        readonly property real angle: pulled ? lifecycle.angle : baseAngle
        readonly property point movingTip: lifecycle.tip
        readonly property point tip: pulled ? movingTip : base
        readonly property point axis: direction(angle)
        readonly property point neck: Qt.point(tip.x + axis.x * (JackDimensions.barrelLength - 5) * bay.componentScale,
            tip.y + axis.y * (JackDimensions.barrelLength - 5) * bay.componentScale)
        readonly property bool horizontal: Math.abs(angle) === 90
        readonly property real length: speaker || microphone ? bay.speakerHeight : bay.cableLength
        readonly property real diameter: speaker || microphone ? bay.speakerWidth : bay.cableWidth
        readonly property bool tipVisible: pulled ? !(magnet || homePreview) : !seated
        function confined(x, y) {
            return Qt.point(Math.max(5, Math.min(bay.paintScreen.width - 5, x)),
                Math.max(5, Math.min(bay.paintScreen.height - 5, y)));
        }
        function direction(a) {
            const r = a * Math.PI / 180;
            return Qt.point(-Math.sin(r),Math.cos(r));
        }
        function contact(row) {
            return bay.registry?.fittedSeat(row,bay.componentScale,speaker)
                ?? Qt.point(row.jointPoint.x - direction(row.angle).x * (speaker ? 0 : 6 * bay.componentScale),
                    row.jointPoint.y - direction(row.angle).y * (speaker ? 0 : 6 * bay.componentScale));
        }
        readonly property bool keepsParkedAngle: !microphone && !speaker && parkedHere && !seated
        readonly property real baseAngle: seated?.angle
            ?? (keepsParkedAngle ? parkedAngle : onLauncher ? launcherAngle : fallbackAngle)
        readonly property rect parkedBounds: keepsParkedAngle
            ? lifecycle.bounds(base, baseAngle, diameter, length) : Qt.rect(0, 0, 0, 0)
        // Keep the real hit region registered to the painted parked angle.
        width: keepsParkedAngle ? parkedBounds.width : Math.abs(baseAngle) === 90 ? length : diameter
        height: keepsParkedAngle ? parkedBounds.height : Math.abs(baseAngle) === 90 ? diameter : length
        x: keepsParkedAngle ? parkedBounds.x : base.x - (baseAngle === 90 ? length : baseAngle === -90 ? 0 : diameter / 2)
        y: keepsParkedAngle ? parkedBounds.y : base.y - (Math.abs(baseAngle) === 90 ? diameter / 2 : Math.abs(baseAngle) === 180 ? length : 0)
        readonly property bool geometricallyExposed: available && (
            (!microphone && !speaker && !hasForeignSeat && parkedHere)
            || ((bay.shown || bay.launcherVisible)
                && (pulled || (hasForeignSeat ? !!foreign?.visible
                    : bay.shown ? (bay.detachedHardware && !parked || attached || parkedHere
                        || launcherHandle && !!output.cordEnd)
                    : !microphone && !speaker && (parkedHere || onLauncher)))))
        visible: geometricallyExposed && Cord.cordHeadPresented(bay.deckWindow?.cordsVisible !== false,
            microphone || speaker, pressed || pulled)
        enabled: visible && (bay.shown || bay.launcherVisible || parkedHere || pressed)
        pickupAllowed: bay.capturedHead === null
        pointerSpace: bay.contentItem
        onPullArmed: {
            if (!lifecycle.begin({key: plugId, screen: bay.paintScreen, origin: pullOrigin,
                    tip: base, angle: baseAngle}, microphone || speaker ? null : tracker)) return;
            bay.capturedHead = head;
            pressSeat = base;
            pulledSeat = base;
            handPointer = pullOrigin;
            havePreviousGrabContact = false;
            sweptMagnet = false;
            homePreview = null;
        }
        onPullMoved: delta => {
            if (!lifecycle.active || lifecycle.context.screen !== bay.paintScreen) return;
            pulledSeat = confined(pressSeat.x + delta.x, pressSeat.y + delta.y);
            const rigid = microphone || speaker;
            const previousHand = handPointer;
            handPointer = rigid ? pulledSeat : confined(pullOrigin.x + delta.x, pullOrigin.y + delta.y);
            const state = lifecycle.sample(delta, handPointer, {
                depth: neckDepth, rigidTip: rigid ? pulledSeat : null, home: homeRow,
                kind: fitKind, canFit: !!bay.registry
            });
            const probe = state.contact;
            const away = Math.hypot(delta.x, delta.y) > 11;
            const returning = bay.shown && homeRow && !(bay.registry?.reservedBy(homeRow.id) || "")
                && Math.hypot(pulledSeat.x - homeRow.point.x, pulledSeat.y - homeRow.point.y) <= 13;
            homePreview = returning && !microphone && !speaker ? homeRow : null;
            const canGrab = away && !returning;
            const direct = bay.registry?.grabCandidate(plugId, probe, 13, fitKind, canGrab) ?? null;
            const swept = !direct && canGrab && !microphone && !speaker && havePreviousGrabContact
                ? bay.registry?.sweptGrabCandidate(plugId, state.guide, previousGrabContact, probe,
                    Qt.point(handPointer.x - previousHand.x, handPointer.y - previousHand.y), fitKind,
                    sweptMagnet ? magnet?.id : null) : null;
            const candidate = direct ?? swept ?? null;
            const guideSocket = candidate ?? homePreview;
            lifecycle.aim({point: handPointer, rigidTip: rigid ? pulledSeat : null,
                depth: neckDepth, angle: rigid ? baseAngle : state.angle,
                candidate, seatedAngle: guideSocket?.angle,
                seatTip: guideSocket ? contact(guideSocket) : null});
            sweptMagnet = !!swept;
            previousGrabContact = probe;
            havePreviousGrabContact = true;
        }
        onPullEnded: (position,dropped) => {
            const release = lifecycle.finish(plugId, bay.paintScreen, dropped);
            if (bay.capturedHead === head) bay.capturedHead = null;
            if (release) {
                const back = bay.shown && homeRow && !(bay.registry?.reservedBy(homeRow.id) || "")
                    && Math.hypot(pulledSeat.x - homeRow.point.x,pulledSeat.y - homeRow.point.y) <= 13;
                const releaseStillNear = !sweptMagnet
                    || Math.hypot(position.x - handPointer.x, position.y - handPointer.y) <= 8;
                const fitted = lifecycle.settle(release, {
                    commit(candidate) {
                        const ok = !!(candidate && releaseStillNear && bay.registry?.attach(plugId,candidate.id,fitKind))
                            || (!back && !candidate && bay.registry?.attachClosedLauncher(plugId, position, fitKind) === true);
                        if (!ok) bay.registry?.detach(plugId);
                        return ok;
                    },
                    seated: () => back,
                    place(pose) {
                        if (launcherHandle && bay.launcherVisible) {
                            const origin = bay.launcherFace;
                            const clearOfTopRail = origin.y > bay.paintScreen.height / 2
                                || pulledSeat.y > origin.y + origin.height + 12;
                            movedAtLauncher = clearOfTopRail && !(pulledSeat.x >= origin.x - 12 && pulledSeat.x <= origin.x + origin.width + 12
                                && pulledSeat.y >= origin.y - 12 && pulledSeat.y <= origin.y + origin.height + 12);
                            launcherParkedSeat = release.tip;
                            if (!movedAtLauncher) {
                                lifecycle.clearParking();
                                return null;
                            }
                        }
                        return pose;
                    }
                });
                parked = !fitted && !back && !!lifecycle.parkedPose;
            }
            homePreview = null;
            sweptMagnet = false;
        }

        MediaDeckMovingCableHead {
            objectName: visible ? head.objectName + "Art" : ""
            visible: !head.microphone && !head.speaker
            tip: Qt.point(head.tip.x - head.x, head.tip.y - head.y)
            angle: head.angle
            barrelScale: bay.componentScale
            tipVisible: head.tipVisible
            hovered: head.containsMouse && !head.pressed
            held: head.pressed
        }
        Item {
            id: headArt
            visible: head.microphone || head.speaker
            objectName: visible ? head.objectName + "Art" : ""
            width: head.speaker ? bay.speakerWidth : head.microphone ? bay.speakerWidth / bay.componentScale : JackDimensions.barrelSpan
            height: head.speaker ? bay.speakerHeight : head.microphone ? bay.speakerHeight / bay.componentScale : JackDimensions.barrelLength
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
            MediaDeckDetachableSpeakerHousing {
                anchors.fill: parent
                fittedNeck: !head.tipVisible
                visible: head.speaker
            }
            MediaDeckDetachableMicHousing {
                x: (parent.width - width) / 2
                width: bay.speakerWidth
                height: bay.speakerHeight
                transformOrigin: Item.Top
                scale: 1 / bay.componentScale
                collarShoulder: 5.8 * bay.componentScale
                visible: head.microphone
                held: head.pressed
                objectName: bay.widgetId + "PatchMicrophoneGrille"
            }
        }
    }
}
