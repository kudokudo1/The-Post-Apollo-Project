import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckAccessoryExtraction.js" as Extraction

// A visual bay for ordinary widgets. No service, device, or audio authority.
PanelWindow {
    id: bay
    // An ordinary attached hardware surface must not outrank an open
    // foreground menu on its own output. Purely presentational: no seat,
    // route, capture or physical placement changes, and no cross-output
    // lowering. Detached desktop hardware has a separate layer owner.
    property var foregroundMenu: null
    readonly property bool foregroundMenuOnOutput: !detachedHardware
        && foregroundMenu?.menuOpen === true && !!paintScreen
        && !!foregroundMenu.screen && (foregroundMenu.screen === paintScreen
            || (!!paintScreen.name && foregroundMenu.screen.name === paintScreen.name))
    property bool desktopParked: false
    property var desktopPark: null
    property var desktopDrop: null
    property bool workspaceManaged: false
    property bool workspaceWorking: false
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: bay.workspaceManaged && bay.detachedHardware && !microphone.hasForeignSeat
            && !localSpeaker.hasForeignSeat && !separateSpeakerHead.hasForeignSeat
        workingMode: bay.workspaceWorking
        grabActive: bay.workspaceManaged && !!bay.capturedHead
        raiseOnAcquire: !bay.desktopParked
        fallbackTier: bay.desktopParked ? "bottom" : "overlay"
    }
    property real detachedAngle: 0
    property bool detachedMicrophone: false
    property bool detachedSpeaker: false
    readonly property bool detachedHardware: detachedMicrophone || detachedSpeaker
    property bool inlineSwitchEnabled: true
    property point detachedA: Qt.point(0, 0)
    required property string widgetId
    required property var sourceScreen
    required property bool hostVisible
    required property rect face
    property bool speakerOutput: false
    property bool separateSpeaker: false
    // Exact stock capsule in its own MIC IN jack. Visibility, hover and a
    // foreign microphone's reservations are not capture authorization.
    readonly property bool stockMicrophoneSeated: !detachedHardware
        && microphone.homeRow?.id === widgetId + ":mic-in"
        && microphone.attached && !microphone.pulled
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
    readonly property var usbCPose: usbCVisible
        ? usbCReceptacle.poseIn(bay.contentItem,Qt.point(0,0)) : null
    // Use the painted receptacle's own geometry for typed patching. A hidden
    // socket retains its identity but cannot acquire a newly dragged head.
    readonly property var usbCPatchPort: {
        if (!usbCEnabled) return null;
        const output = sourceScreen ?? launcherScreen;
        const same = output && launcherScreen && (output === launcherScreen
            || (!!output.name && output.name === launcherScreen.name));
        return {
            id: widgetId + ":usb-c", connector: "usb-c", screen: output,
            point: usbCPose?.point ?? Qt.point(-1,-1), visible: !!usbCPose,
            launcherFace: same ? launcherFace : null,
            outward: usbCPose?.outward ?? Qt.point(0,-1)
        };
    }
    property bool bottomLeftOutput: false
    property rect launcherFace: Qt.rect(0, 0, 0, 0)
    property var launcherScreen: null
    readonly property bool launcherOnDeckScreen: !!launcherScreen && launcherScreen === deckWindow?.screen
        && launcherFace.width >= 14 && launcherFace.height >= 12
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
    function projectSocketPoint(socket,x,y) {
        return Cord.mountedPoint(socket,bay.contentItem,x,y);
    }
    function portFrame(collar,localPoint) {
        return Cord.mountedSocketFrame(collar,localPoint,
            (socket,x,y) => bay.projectSocketPoint(socket,x,y));
    }
    readonly property var outFrame: portFrame(outCollar,outCollar.contactCenter)
    readonly property var micFrame: portFrame(micCollar,micCollar.contactCenter)
    readonly property var speakerFrame: portFrame(speakerCollar,speakerCollar.contactCenter)
    readonly property real outAngle: outFrame?.angle ?? 0
    readonly property point outAnchor: portFrame(outCollar,outCollar.acquisitionPoint)?.point ?? Qt.point(-1,-1)
    readonly property point outLip: outFrame?.point ?? Qt.point(-1,-1)
    readonly property point looseSeat: outFacesDown
        ? Qt.point(outBottomX + 24, Math.min(sourceScreen.height - 5, outBottom + cableLength + 9))
        : outOnLeft ? Qt.point(Math.max(cableLength + 4, outWall - cableLength - 10), outY)
        : Qt.point(wall + side * Math.min(edgeRoom - cableLength - 4, cableLength + 10),
        Math.min((sourceScreen?.height ?? 0) - 12, outY + 36))
    readonly property var registry: !desktopParked && paintScreen && paintScreen === deckWindow?.screen
        ? deckWindow.patchRegistry : null
    function withRetreat(row) {
        const adoptable = !hostVisible && launcherOnDeckScreen && launcherRetreat.x >= 0;
        return Object.assign({}, row, {retreatPoint: launcherRetreat, retreatAxis: launcherCordAxis,
            closedLauncherOwner: adoptable ? widgetId : "",
            closedLauncherRect: adoptable ? launcherFace : null});
    }
    readonly property var socketRows: detachedHardware ? [] : [withRetreat(micSocket.row), withRetreat(outSocket.row)].concat(separateSpeaker ? [withRetreat(speakerSocket.row)] : [])
    property Item capturedHead: null

    screen: paintScreen
    visible: !!paintScreen && (shown || usbCVisible || !!capturedHead)
    anchors { top:true; left:true; bottom:true; right:true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom
        : foregroundMenuOnOutput ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        HeadInputRegion { head: microphone }
        HeadInputRegion { head: localSpeaker }
        HeadInputRegion { head: separateSpeakerHead }

    }

    MediaDeckUsbCSocket {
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
        contactCenter: Qt.point(width-paintedLeftLip,height/2)
        contactOutward: Qt.point(1,0)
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
        contactCenter: Qt.point(bay.outFacesDown ? paintedLeftLip : width-paintedLeftLip,height/2)
        contactOutward: Qt.point(bay.outFacesDown ? -1 : 1,0)
        x: bay.outFacesDown ? bay.outBottomX - width / 2
            : bay.outSide > 0 ? bay.outWall - 1 : bay.outWall + 1 - width
        y: bay.outFacesDown ? bay.outBottom + width / 2 - 1 - height / 2 : bay.outY - height / 2
        rotation: bay.outFacesDown ? -90 : 0
        transform: Scale { origin.x: outCollar.width / 2; xScale: bay.outFacesDown ? 1 : bay.outSide }
        visible: bay.shown && !bay.detachedHardware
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
    readonly property point separateSpeakerLip: speakerFrame?.point ?? Qt.point(-1,-1)
    MediaDeckExternalPatchSocket {
        id: speakerSocket
        socketId: bay.widgetId + ":speaker-out"
        anchor: bay.portFrame(speakerCollar,speakerCollar.acquisitionPoint)?.point ?? Qt.point(-1,-1)
        paintedLip: bay.separateSpeakerLip
        paintedCollar: !!bay.speakerFrame && speakerCollar.visible
        angle: bay.speakerFrame?.angle ?? 0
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
        fallbackAngle: bay.speakerFrame?.angle ?? 0
        speaker: true
        available: bay.separateSpeakerShown
        Accessible.name: bay.widgetId + " detachable speaker, visual only"
    }

    MediaDeckExternalPatchSocket {
        id: micSocket
        socketId: bay.widgetId + ":mic-in"
        anchor: bay.portFrame(micCollar,micCollar.acquisitionPoint)?.point ?? Qt.point(-1,-1)
        paintedLip: bay.micFrame?.point ?? Qt.point(-1,-1)
        paintedCollar: !!bay.micFrame && micCollar.visible
        angle: bay.micFrame?.angle ?? 0; role: "in"; available: bay.shown && !!bay.registry
        homePlug: microphone.plugId; occupant: microphone.parked ? "" : homePlug
    }
    MediaDeckExternalPatchSocket {
        id: outSocket
        socketId: bay.widgetId + ":out"
        anchor: bay.outAnchor; paintedLip: bay.outLip
        paintedCollar: !!bay.outFrame && outCollar.visible
        angle: bay.outAngle; role: "out"; available: bay.shown && !!bay.registry
        homePlug: bay.widgetId + (bay.speakerOutput ? ":speaker" : ":out-plug")
        occupant: bay.speakerOutput ? localSpeaker.parked ? "" : homePlug
            : stockCord.endpointA.socketKey === socketId ? homePlug : ""
        speakerClear: bay.speakerOutput
        layoutPassive: !bay.speakerOutput && !bay.detachedHardware && bay.widgetId !== "cpu-plus"
    }

    MediaDeckApolloSongAnalog {
        id: stockCord
        layoutCatalogued: !bay.speakerOutput && !bay.detachedHardware
        sourceScreen: bay.speakerOutput || bay.detachedHardware ? null : bay.paintScreen
        hardwareScale: bay.componentScale
        cordId: bay.widgetId
        registry: bay.registry
        homeRow: bay.speakerOutput || bay.detachedHardware ? null : bay.withRetreat(outSocket.row)
        homePainted: bay.shown
        homeLauncherPreference: bay.launcherCordFromTop ? "top" : ""
        initialSocket: bay.speakerOutput || bay.detachedHardware ? "" : bay.widgetId + ":out"
        otherHardwareHeld: !!bay.capturedHead
        initialB: bay.shown ? bay.looseSeat : null
        secondLooseAngle: 180
        cordsVisible: bay.deckWindow?.cordsVisible !== false
        layoutHasInlineMode: bay.inlineSwitchEnabled
        inlineSwitchEnabled: bay.inlineSwitchEnabled && bay.shown && !bay.capturedHead
        switchOccluder: bay.chassis
    }
    PatchHead {
        id: microphone
        objectName: bay.widgetId + "PatchMicGrip"
        plugId: bay.widgetId + ":mic"
        homeRow: bay.detachedMicrophone ? null : micSocket.row
        fallbackSeat: bay.detachedMicrophone ? bay.detachedA : micSocket.paintedLip
        fallbackAngle: bay.detachedMicrophone ? bay.detachedAngle : bay.micFrame?.angle ?? 0
        microphone: true
        available: !bay.detachedSpeaker
        Accessible.name: bay.widgetId + " detachable microphone, visual only"
    }
    PatchHead {
        id: localSpeaker
        objectName: bay.widgetId + "PatchOutputGrip"
        plugId: bay.widgetId + ":speaker"
        homeRow: bay.detachedSpeaker ? null : outSocket.row
        fallbackSeat: bay.detachedSpeaker ? bay.detachedA : bay.outLip
        fallbackAngle: bay.detachedSpeaker ? bay.detachedAngle : bay.outAngle
        speaker: true
        available: bay.speakerOutput || bay.detachedSpeaker
        Accessible.name: bay.widgetId + " detachable speaker, visual only"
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
        property bool parked: false
        MediaDeckCordGrip {
            id:lifecycle
            outputClip:Qt.rect(2,2,Math.max(0,(bay.paintScreen?.width??0)-4),Math.max(0,(bay.paintScreen?.height??0)-4))
            sleeveSpan:head.diameter
            sleeveLength:head.length
            forwardPin:head.pinDepth
        }
        readonly property var park: lifecycle.parkedOn(plugId, bay.paintScreen)
        readonly property point parkedSeat: park?.tip ?? fallbackSeat
        readonly property real parkedAngle: park?.angle ?? fallbackAngle
        readonly property bool parkedHere: parked && !!park && bay.onPaintScreen(parkedSeat)
        property point pulledSeat
        property point pressSeat
        readonly property var magnet: lifecycle.candidate
        readonly property real pinDepth:13*(speaker?1:bay.componentScale)
        property var extraction:null
        property var ejectState:null
        property real ejectProgress:0
        readonly property bool ejecting:!!ejectState
        readonly property real pinExposure: Math.max(0,Math.min(13,
            (ejectState?ejectState.distance*ejectProgress:extraction&&!extraction.cleared?extraction.progress:pinDepth)/(speaker?1:bay.componentScale)))
        readonly property real neckDepth: (JackDimensions.barrelLength - 1) * bay.componentScale
        readonly property bool hasForeignSeat: !!(bay.registry?.hasFit?.(plugId)
            ?? bay.registry?.reservations?.[plugId])
        readonly property var foreign: bay.registry?.liveFit?.(plugId) ?? bay.registry?.fitted(plugId)
        readonly property bool attached: !hasForeignSeat && !parked && !!homeRow
            && !(bay.registry?.reservedBy(homeRow.id) || "")
        readonly property var seated: (foreign?.visible ? foreign : null) ?? (attached && bay.shown ? homeRow : null)
        readonly property point base: seated ? contact(seated) : parkedHere ? parkedSeat : fallbackSeat
        readonly property real angle: pulled ? lifecycle.angle : baseAngle
        readonly property point movingTip: lifecycle.tip
        readonly property point tip: pulled ? movingTip : base
        readonly property point axis: direction(angle)
        readonly property real length: bay.speakerHeight
        readonly property real diameter: bay.speakerWidth
        readonly property bool tipVisible: pulled ? !magnet : !seated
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
        readonly property real baseAngle: seated?.angle ?? (parkedHere ? parkedAngle : fallbackAngle)
        // Keep the input island on the original press frame. A live
        // destination may change position or disappear while the art moves.
        readonly property var pickupFrame: lifecycle.context?.screen === bay.paintScreen
            ? lifecycle.context : null
        readonly property point inputBase: pickupFrame?.tip ?? base
        readonly property real inputAngle: pickupFrame?.angle ?? baseAngle
        width: Math.abs(inputAngle) === 90 ? length : diameter
        height: Math.abs(inputAngle) === 90 ? diameter : length
        x: inputBase.x - (inputAngle === 90 ? length : inputAngle === -90 ? 0 : diameter / 2)
        y: inputBase.y - (Math.abs(inputAngle) === 90 ? diameter / 2 : Math.abs(inputAngle) === 180 ? length : 0)
        visible: available && (!!pickupFrame || bay.shown && (pulled || (hasForeignSeat ? !!foreign?.visible
            : (bay.detachedHardware && !parked) || attached || parkedHere)))
        enabled: visible && !ejecting
        pickupAllowed: !bay.capturedHead && !stockCord.captured
        pointerSpace: bay.contentItem
        unplugAvailable:enabled&&!!seated&&bay.shown&&!bay.capturedHead&&!stockCord.captured
        unplugWitness:unplugAvailable?String(seated.id):""
        onUnplugRequested: ejectExact()
        function ejectExact(){
            if(!unplugAvailable||!seated||!bay.paintScreen)return false;
            const screen=bay.paintScreen,angle=baseAngle;
            const origin=Qt.point(base.x+axis.x*headArt.shoulderTravel,base.y+axis.y*headArt.shoulderTravel);
            const plan=Extraction.eject(origin,angle,diameter,length,pinDepth,bay.componentScale,screen);
            if(!plan||!lifecycle.park({key:plugId,screen,tip:origin,angle}))return false;
            ejectProgress=0;ejectState=Object.assign({},plan,{screen});
            // Clear both stock occupancy and the exact foreign reservation
            // before moving. This also withdraws the real Cherry mic gate.
            parked=true;bay.registry?.detach(plugId);
            ejectMotion.start();return true;
        }
        NumberAnimation{id:ejectMotion;target:head;property:"ejectProgress";from:0;to:1;duration:220;easing.type:Easing.OutCubic
            onFinished:head.ejectState=null
        }
        onEjectProgressChanged:{
            const q=ejectState;if(!q)return;
            if(q.screen!==bay.paintScreen){ejectMotion.stop();ejectState=null;return;}
            lifecycle.park({key:plugId,screen:q.screen,angle:q.angle,tip:Qt.point(q.origin.x+(q.end.x-q.origin.x)*ejectProgress,q.origin.y+(q.end.y-q.origin.y)*ejectProgress)});
        }
        desktopSaveAvailable: bay.detachedHardware && !bay.desktopParked && !!bay.desktopPark
            && !seated && !hasForeignSeat && !bay.capturedHead
        onDesktopSave: bay.desktopPark([{x:base.x,y:base.y,angle:baseAngle}])
        Accessible.description: desktopSaveAvailable ? "Save this unplugged module to Desktop." : ""
        HoverHandler { id: desktopGearHover }
        MediaDeckDesktopSaveKey {
            anchors.horizontalCenter:parent.horizontalCenter
            anchors.bottom:parent.bottom
            width:Math.min(parent.width,52)
            height:Math.min(parent.height,19)
            visible:head.desktopSaveAvailable && desktopGearHover.hovered && !head.pressed
            onRequested:head.desktopSave()
        }
        onPullArmed: {
            if (!lifecycle.begin({key: plugId, screen: bay.paintScreen, origin: pullOrigin,
                    tip: base, angle: baseAngle}, null)) return;
            bay.capturedHead = head;
            pressSeat=seated?Qt.point(base.x+axis.x*headArt.shoulderTravel,base.y+axis.y*headArt.shoulderTravel):base;
            pulledSeat = pressSeat;
            extraction=seated?Extraction.begin(pressSeat,baseAngle,Extraction.clearance(pinDepth,bay.componentScale)):null;
        }
        onPullMoved: delta => {
            if (!lifecycle.active || lifecycle.context.screen !== bay.paintScreen) return;
            if(extraction){
                const guided=Extraction.drag(extraction,delta);if(!guided)return;
                extraction=guided.state;pulledSeat=confined(guided.tip.x,guided.tip.y);
                if(!extraction.cleared){lifecycle.aim({point:pulledSeat,rigidTip:pulledSeat,depth:neckDepth,
                    angle:extraction.angle,seatTip:pulledSeat,candidate:null});return;}
            }else pulledSeat = confined(pressSeat.x + delta.x, pressSeat.y + delta.y);
            const state = lifecycle.sample(delta, pulledSeat, {
                depth: neckDepth, rigidTip: pulledSeat, home: homeRow,
                kind: fitKind, canFit: !!bay.registry
            });
            const returning = (!extraction||extraction.away) && bay.shown && homeRow && !(bay.registry?.reservedBy(homeRow.id) || "")
                && Math.hypot(pulledSeat.x - homeRow.point.x, pulledSeat.y - homeRow.point.y) <= 13;
            const canAttach = !bay.workspaceManaged || bay.looseLayerState.allowsNewConnection;
            const candidate = canAttach && (!extraction||extraction.away) ? bay.registry?.grabCandidate(plugId, state.contact, 13, fitKind,
                Math.hypot(delta.x, delta.y) > 11 && !returning) ?? null : null;
            lifecycle.aim({point: pulledSeat, rigidTip: pulledSeat, depth: neckDepth,
                angle: lifecycle.context.angle, candidate, seatedAngle: candidate?.angle,
                seatTip: candidate ? contact(candidate) : null});
        }
        onPullEnded: (position,dropped) => {
            const workAllowed = !bay.workspaceManaged || bay.looseLayerState.allowsWorkDrop;
            const canAttach = !bay.workspaceManaged || bay.looseLayerState.allowsNewConnection;
            const release = lifecycle.finishOnOutput(plugId,bay.paintScreen,dropped,position);
            if (bay.capturedHead === head) bay.capturedHead = null;
            const priorExtraction=extraction;extraction=null;
            if (!release || priorExtraction&&!priorExtraction.cleared) return;
            const back = (!priorExtraction||priorExtraction.away) && release.insideOutput && bay.shown && homeRow
                && !(bay.registry?.reservedBy(homeRow.id) || "")
                && Math.hypot(pulledSeat.x - homeRow.point.x,pulledSeat.y - homeRow.point.y) <= 13;
            const fitted = lifecycle.settle(release, {
                commit(candidate) {
                    const ok = !!(canAttach && candidate && bay.registry?.attach(plugId,candidate.id,fitKind));
                    if (!ok) bay.registry?.detach(plugId);
                    return ok;
                },
                seated: () => back
            });
            parked = !fitted && !back && !!lifecycle.parkedPose;
            if (bay.desktopParked && parked && release.insideOutput)
                bay.desktopDrop?.([{x:release.tip.x,y:release.tip.y,angle:release.angle}],position,workAllowed);
        }

        Item {
            id: headArt
            visible: head.microphone || head.speaker
            objectName: visible ? head.objectName + "Art" : ""
            width: head.speaker ? bay.speakerWidth : head.microphone ? bay.speakerWidth / bay.componentScale : JackDimensions.barrelSpan
            height: head.speaker ? bay.speakerHeight : head.microphone ? bay.speakerHeight / bay.componentScale : JackDimensions.barrelLength
            readonly property real shoulderTravel: !head.pulled && head.seated && visible
                && JackDimensions.hasPaintedShoulder(head.seated)
                ? JackDimensions.shoulderClearance(JackDimensions.lipAlongAxis(head.tip,
                    (head.speaker ? head.seated.speakerLip : null) ?? head.seated.jointPoint,
                    head.axis), JackDimensions.fittedCapsuleShoulder) : 0
            x: head.tip.x - head.x - width / 2 + head.axis.x * shoulderTravel
            y: head.tip.y - head.y + head.axis.y * shoulderTravel
            transform: [
                Scale { origin.x: headArt.width / 2; origin.y: 0; xScale: head.speaker ? 1 : bay.componentScale; yScale: xScale },
                Rotation { origin.x: headArt.width / 2; origin.y: 0; angle: head.angle }
            ]
            Item {
                anchors.horizontalCenter:parent.horizontalCenter
                width:10;y:-head.pinExposure;height:7+head.pinExposure;clip:true
                visible:head.tipVisible
                MediaDeckJackContactPin{anchors.horizontalCenter:parent.horizontalCenter;shoulderY:7+head.pinExposure}
            }
            MediaDeckDetachableSpeakerHousing {
                anchors.fill: parent
                fittedNeck: !head.tipVisible
                visible: head.speaker
                held: head.pressed
                hovered: head.containsMouse
            }
            MediaDeckDetachableMicHousing {
                x: (parent.width - width) / 2
                width: bay.speakerWidth
                height: bay.speakerHeight
                transformOrigin: Item.Top
                scale: 1 / bay.componentScale
                collarShoulder: head.tipVisible ? 5.8 * bay.componentScale : JackDimensions.fittedCapsuleShoulder
                visible: head.microphone
                held: head.pressed
                hovered: head.containsMouse
                objectName: bay.widgetId + "PatchMicrophoneGrille"
            }
        }
    }
}
