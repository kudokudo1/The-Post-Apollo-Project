import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as Cord

// Showing the cable is not authority. Only deliberately reseating one
// end with both ends at their exact home sockets can start the audio lease.
PanelWindow {
    id: lead
    objectName: "appControlReceiverEmpressLead"
    required property var deckWindow
    required property var appWindow
    property bool launcherRevealRequested: false
    // Visual intent only; a future explicit route action can consume it.
    property string channelMode: "stereo"
    property var dockScreen: null
    property real dockTopReservation: 0
    property rect deckLauncherFace: Qt.rect(0,0,0,0)
    property rect appLauncherFace: Qt.rect(0,0,0,0)
    readonly property var sourceScreen: deckWindow?.screen ?? null
    readonly property bool deckOpen: deckWindow?.menuOpen === true
    readonly property bool appOpen: appWindow?.menuOpen === true
    readonly property bool dockOnSource: !!sourceScreen && dockScreen === sourceScreen
    readonly property var patchRegistry: deckWindow?.patchRegistry ?? null
    readonly property string appSocketKey: "app-control:empress-out"
    readonly property string appPlugKey: "app-control:empress-plug"
    readonly property string receiverPlugKey: "app-control:receiver-empress-plug"
    readonly property string receiverSocketKey: deckWindow?.receiverEmpressSocketId ?? "receiver:empress-in"
    readonly property bool receiverHomeAvailable: !patchRegistry?.reservedBy(receiverSocketKey)
    readonly property bool receiverOwnHeadVisible: receiverHomeAvailable || receiverGrip.parked
    readonly property bool appHomeAvailable: !patchRegistry?.reservedBy(appSocketKey)
    readonly property bool appOwnHeadVisible: appHomeAvailable || appGrip.parked
    readonly property string streamId: deckWindow?.empressPatchSourceId ?? ""
    readonly property var liveStream: deckWindow?.empressCableStream ?? null
    property var leasedStream: null
    property bool audioVerified: false
    property string audioNotice: ""
    readonly property bool keepSelection: audioVerified && audioWorker.running
    readonly property bool seatedForAudio: appHomeAvailable && receiverHomeAvailable
        && !appGrip.parked && !receiverGrip.parked
    function stopAudio() {
        audioVerified = false;
        leasedStream = null;
        audioWorker.running = false;
    }
    function tryAudioReseat() {
        if (!fullPatch || !seatedForAudio || !liveStream || audioWorker.running) return false;
        const serial = streamId;
        const nodeId = String(liveStream.properties?.["object.id"] ?? liveStream.id ?? "");
        if (!/^[1-9][0-9]*$/.test(serial) || !/^[0-9]+$/.test(nodeId)) return false;
        leasedStream = liveStream;
        audioNotice = "VERIFYING EMP IN";
        audioWorker.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/audio/receiver_emp_seated.py"), serial, nodeId]);
        return true;
    }
    onLiveStreamChanged: if (leasedStream && liveStream !== leasedStream) stopAudio()
    onSeatedForAudioChanged: if (!seatedForAudio && leasedStream) stopAudio()
    onFullPatchChanged: if (!fullPatch && leasedStream && !audioVerified) stopAudio()
    Binding {
        target: lead.deckWindow
        property: "empressCableKeepsSelection"
        when: !!target && ("empressCableKeepsSelection" in target)
        value: lead.keepSelection
    }
    Process {
        id: audioWorker
        stdinEnabled: true
        stdout: SplitParser {
            onRead: raw => {
                let result;
                try { result = JSON.parse(raw); } catch (_) { return; }
                if (!lead.leasedStream || lead.leasedStream !== lead.liveStream) return;
                if (result.state === "linked" && lead.seatedForAudio
                        && (lead.fullPatch || lead.audioVerified)) {
                    lead.audioVerified = true;
                    lead.audioNotice = "EMP IN / CONNECTED";
                } else if (result.state === "failed") {
                    lead.audioVerified = false;
                    lead.audioNotice = "EMP IN / " + result.message;
                } else lead.stopAudio();
            }
        }
        onExited: {
            lead.audioVerified = false;
            lead.leasedStream = null;
            if (lead.audioNotice === "EMP IN / CONNECTED") lead.audioNotice = "";
        }
    }
    readonly property real appTop: appWindow?.screen === dockScreen
        && appWindow?.exclusionMode !== ExclusionMode.Ignore ? dockTopReservation : 0
    readonly property point appPoint: appWindow?.empressPatchPort ?? Qt.point(-1,-1)
    readonly property point appLip: Qt.point(appWindow?.empressPatchLipX ?? -1, appPoint.y + appTop)
    readonly property point receiverPoint: deckWindow?.receiverEmpressInputPort ?? Qt.point(-1,-1)
    readonly property point receiverLip: Qt.point(deckWindow?.receiverEmpressInputLipX ?? -1, receiverPoint.y)
    readonly property rect recorderBody: deckWindow?.receiverEmpressRecorderBody ?? Qt.rect(0,0,0,0)
    readonly property rect appFace: appWindow?.empressPatchFace ?? Qt.rect(0,0,0,0)
    readonly property real scaleFactor: deckWindow?.sharedJackScale ?? JackDimensions.normalScale
    Binding {
        target: lead.appWindow
        property: "jackVisualScale"
        when: !!target && "jackVisualScale" in target && target.screen === lead.sourceScreen
        value: lead.scaleFactor
    }
    readonly property real plugLength: JackDimensions.barrelLength * scaleFactor
    readonly property real plugWidth: JackDimensions.barrelSpan * scaleFactor

    // A right-facing App Control port and a left-facing Receiver port must
    // have real air between them. Do not draw across overlapped windows.
    readonly property bool sameOutput: !!sourceScreen && appOpen && appWindow.screen === sourceScreen
    readonly property bool paired: appHomeAvailable && receiverHomeAvailable
        && !appGrip.parked && !receiverGrip.parked && !appGrip.pulled && !receiverGrip.pulled
    readonly property bool verifiedSeatedPair: paired && fullPatch
    property string lastPairOutput: ""
    function rememberVisiblePair() {
        if (!verifiedSeatedPair) return;
        lastPairOutput = sourceScreen?.name ?? "";
    }
    onVerifiedSeatedPairChanged: rememberVisiblePair()
    readonly property bool dockPair: paired && dockOnSource && lastPairOutput !== ""
        && lastPairOutput === sourceScreen?.name
        && (!appWindow?.screen || appWindow.screen === sourceScreen)
    readonly property bool attachedSource: sameOutput && pointOnOutput(appLip)
        && appOwnHeadVisible
    readonly property bool unobstructed: pointOnOutput(receiverLip)
        && receiverLip.x - appLip.x > 2 * plugLength + 7
        && (!recorderBody.width || Math.max(appLip.y,receiverLip.y) + 15 < recorderBody.y
            || Math.min(appLip.y,receiverLip.y) - 15 > recorderBody.y + recorderBody.height
            || recorderBody.x + recorderBody.width < appLip.x || recorderBody.x > receiverLip.x)
    readonly property bool fullPatch: deckOpen && attachedSource && unobstructed && receiverOwnHeadVisible
        && !appGrip.heldLauncherRoute
    readonly property point tuckedAt: Qt.point(appLip.x - 4,
        Math.min(appFace.y + appTop + appFace.height - 8, appLip.y + Math.max(28,plugWidth + 6)))
    readonly property bool appCanTuck: attachedSource && pointOnOutput(tuckedAt)
        && tuckedAt.y > appLip.y + 16 && appLip.x + plugLength + 5 < sourceScreen.width
    // A closed App Control is still logically attached. Keep its mate
    // visible at EMP IN and let the wire turn into the nearby deck edge.
    readonly property bool receiverMountExposed: deckOpen && pointOnOutput(receiverLip)
        && receiverLip.x > plugLength + 8
    readonly property bool receiverCoveredByApp: sameOutput && appFace.width > 0
        && receiverGrip.x < appFace.x + appFace.width && receiverGrip.x + receiverGrip.width > appFace.x
        && receiverGrip.y < appFace.y + appTop + appFace.height
        && receiverGrip.y + receiverGrip.height > appFace.y + appTop
    readonly property bool receiverCanTuck: !fullPatch && receiverMountExposed
        && receiverOwnHeadVisible && !appGrip.heldLauncherRoute
        && (!receiverCoveredByApp || receiverGrip.pressed)
    // Case overlap selects two local cable routes; it does not turn either
    // exposed physical head into unpickable decoration.
    readonly property bool appCanGrab: attachedSource
        && (fullPatch || appCanTuck || !!deckDockMouth)
    readonly property bool receiverCanGrab: receiverOwnHeadVisible && (fullPatch || receiverCanTuck)
    readonly property point receiverTuck: Qt.point(receiverLip.x + 4,
        Math.max(5, receiverLip.y - Math.max(28, plugWidth + 6)))
    MediaDeckExternalPatchSocket {
        id: appPort
        socketId: lead.appSocketKey
        homePlug: lead.appPlugKey
        anchor: Qt.point(lead.appPoint.x, lead.appPoint.y + lead.appTop)
        paintedLip: lead.appLip
        speakerClear: false
        available: lead.sameOutput && lead.pointOnOutput(lead.appLip)
        occupant: lead.appHomeAvailable && !appGrip.parked
            && !appGrip.pulled && lead.appCanGrab ? lead.appPlugKey : ""
    }
    Binding {
        target: lead.deckWindow
        property: "appControlPatchSocket"
        when: !!target && ("appControlPatchSocket" in target)
        value: appPort.row
    }
    Binding {
        target: lead.deckWindow
        property: "receiverEmpressPatchOccupant"
        when: !!target && ("receiverEmpressPatchOccupant" in target)
        value: lead.receiverHomeAvailable && !receiverGrip.parked
            && !receiverGrip.pulled && (lead.fullPatch || lead.receiverCanTuck) ? lead.receiverPlugKey : ""
    }
    function pointOnOutput(p) {
        return !!sourceScreen && p.x >= 4 && p.y >= 4 && p.x < sourceScreen.width - 4 && p.y < sourceScreen.height - 4;
    }
    function range(v, lo, hi) { return Math.min(hi, Math.max(lo, v)); }
    readonly property var appDockMouth: dockOnSource && deckOpen && !appOpen
        && lastPairOutput !== "" && lastPairOutput === sourceScreen?.name
        && appHomeAvailable && !appGrip.parked
        ? Cord.launcherMouth(appLauncherFace, receiverGrip.neck, sourceScreen) : null
    readonly property var deckDockMouth: dockPair && !deckOpen && sameOutput
        ? Cord.launcherMouth(deckLauncherFace, appGrip.neck, sourceScreen) : null
    readonly property var closedPairRoute: dockPair && !deckOpen && !appOpen
        ? Cord.launcherRun(appLauncherFace, deckLauncherFace, sourceScreen) : null
    readonly property bool visualHandOrPark: appGrip.pressed || receiverGrip.pressed
        || appGrip.parkedHere || receiverGrip.parkedHere
    readonly property var closedAppLooseTail: appGrip.heldLauncherRoute ?? idleLauncherRoute
    readonly property var idleLauncherRoute: deckOpen && !appOpen && dockOnSource
        && !appDockMouth && appHomeAvailable && !appGrip.parked
        // A visible EMP IN head already owns this cable. A launcher refuge
        // supplies a grip only when there is no exposed physical head.
        && !receiverCanTuck
        ? Cord.launcherTail(appLauncherFace, sourceScreen) : null

    screen: sourceScreen
    visible: visualHandOrPark || fullPatch || appCanTuck || receiverCanTuck || !!closedAppLooseTail
        || !!deckDockMouth || !!closedPairRoute
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        // Only the grab areas receive input. The cable, tuck and window
        // spanning transparent surface never intercept another widget.
        x: Math.floor(appGrip.x)
        y: Math.floor(appGrip.y)
        width: appGrip.enabled ? Math.ceil(appGrip.width) : 0
        height: appGrip.enabled ? Math.ceil(appGrip.height) : 0
        Region {
            x: Math.floor(receiverGrip.x)
            y: Math.floor(receiverGrip.y)
            width: receiverGrip.enabled ? Math.ceil(receiverGrip.width) : 0
            height: receiverGrip.enabled ? Math.ceil(receiverGrip.height) : 0
            intersection: Intersection.Combine
        }
        Region {
            readonly property rect hit: modeSwitch.pointerBounds
            x: Math.floor(hit.x)
            y: Math.floor(hit.y)
            width: Math.ceil(hit.width)
            height: Math.ceil(hit.height)
            intersection: Intersection.Combine
        }
    }

    readonly property rect deckChassis: deckWindow?.externalCordChassis ?? Qt.rect(0,0,0,0)
    readonly property var receiverLocalRoute: receiverCanTuck && !visualHandOrPark
        ? appDockMouth ? Cord.solve(appDockMouth.point, appDockMouth.outward, receiverGrip.neck, receiverGrip.outward)
            : Cord.solve(receiverTuck, Qt.point(-1,0), receiverGrip.neck, receiverGrip.outward)
        : null
    readonly property var retainedVisualRoute: {
        if (!visualHandOrPark || !sourceScreen || (appGrip.launcherFallback && !receiverGrip.enabled)) return null;
        let a = appGrip.enabled && pointOnOutput(appGrip.neck)
            ? {point: appGrip.neck, axis: appGrip.cordAxis} : appDockMouth ? {point: appDockMouth.point, axis: appDockMouth.outward} : null;
        let b = receiverGrip.enabled && pointOnOutput(receiverGrip.neck)
            ? {point: receiverGrip.neck, axis: receiverGrip.cordAxis} : deckDockMouth ? {point: deckDockMouth.point, axis: deckDockMouth.outward} : null;
        if (!a && b) a = Cord.unknownEnd(b.point, sourceScreen.width, sourceScreen.height);
        if (!b && a) b = Cord.unknownEnd(a.point, sourceScreen.width, sourceScreen.height);
        return a && b ? Cord.solve(a.point, a.axis, b.point, b.axis) : null;
    }
    readonly property var cordRoute: retainedVisualRoute ?? (fullPatch ? (paired && deckChassis.width > 0
        ? Cord.underCase(appGrip.neck, appGrip.outward, receiverGrip.neck, receiverGrip.outward, deckChassis)
        : Cord.solve(appGrip.neck, appGrip.outward, receiverGrip.neck, receiverGrip.outward))
        : closedPairRoute ? closedPairRoute
        : deckDockMouth ? Cord.solve(appGrip.neck, appGrip.outward, deckDockMouth.point, deckDockMouth.outward)
        : appCanTuck ? Cord.solve(appGrip.neck, appGrip.outward, tuckedAt, Qt.point(1,0))
        : null)
    MediaDeckRubberLead {
        objectName: "receiverEmpressLocalCable"
        traceMagenta: lead.launcherRevealRequested && lead.paired && !!lead.appDockMouth
        readonly property var crop: Cord.bounds(lead.receiverLocalRoute, 7)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.receiverLocalRoute, x, y)
        startScale: lead.scaleFactor; endScale: startScale
        heldEnd: receiverGrip.pulled ? -1 : 0
        endGlow: receiverGrip.pulled ? Colors.magenta : "transparent"
    }
    MediaDeckRubberLead {
        objectName: "appControlLauncherLooseCable"
        readonly property var crop: Cord.bounds(geometry, 6)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(geometry, x, y)
        readonly property var geometry: lead.closedAppLooseTail && !lead.retainedVisualRoute
            ? Cord.solve(lead.closedAppLooseTail.a, Qt.point(0,1), appGrip.neck, appGrip.outward) : null
        startScale: lead.scaleFactor; endScale: startScale
        heldEnd: appGrip.pulled ? -1 : 0
        endGlow: appGrip.pulled ? Colors.magenta : "transparent"
    }
    MediaDeckRubberLead {
        objectName: "appControlReceiverEmpressCable"
        traceMagenta: lead.launcherRevealRequested && lead.paired
            && (!!lead.closedPairRoute || !!lead.deckDockMouth || lead.fullPatch)
        readonly property var crop: Cord.bounds(lead.cordRoute, 7)
        x: crop.x; y: crop.y; width: crop.width; height: crop.height
        run: Cord.svg(lead.cordRoute, x, y)
        hiddenByCase: lead.fullPatch && lead.paired && lead.deckChassis.width > 0
            ? Qt.rect(lead.deckChassis.x - x, lead.deckChassis.y - y,
                lead.deckChassis.width, lead.deckChassis.height) : Qt.rect(0,0,0,0)
        hiddenCaseCorner: lead.deckWindow?.externalCordChassisCorner ?? 0
        startScale: lead.scaleFactor
        endScale: lead.scaleFactor
        heldEnd: appGrip.pulled ? 1 : receiverGrip.pulled ? -1 : 0
        startGlow: appGrip.pulled ? Colors.magenta : "transparent"
        endGlow: receiverGrip.pulled ? Colors.magenta : "transparent"
    }

    MediaDeckInlineMode {
        id: modeSwitch
        objectName: "appControlEmpressCordChannelMode"
        // The first portion starts at the App Control head, even when the
        // rest of the analog lead bends underneath the Hi-Fi chassis.
        route: Array.isArray(lead.cordRoute) ? lead.cordRoute[0] : lead.cordRoute
        exposed: lead.fullPatch && !appGrip.parked && !receiverGrip.parked
            && !appGrip.pressed && !receiverGrip.pressed && !appGrip.pulled && !receiverGrip.pulled
        occluder: lead.deckChassis
        outputSize: Qt.size(lead.sourceScreen?.width ?? 0, lead.sourceScreen?.height ?? 0)
        channelMode: lead.channelMode
        onSwitchRequested: mode => lead.channelMode = mode
    }

    LinkedEmpressPlug {
        id: appGrip
        objectName: "appControlEmpressOutGrip"
        lip: lead.appLip
        plugId: lead.appPlugKey
        homeSocketId: lead.appSocketKey
        launcherFallback: !!lead.closedAppLooseTail
        outwardSign: 1
        onPressedChanged: if (pressed) lead.activeSide = 1
        Accessible.name: "App Control Empress OUT plug. " + lead.audioNotice
    }
    LinkedEmpressPlug {
        id: receiverGrip
        objectName: "receiverEmpressInputGrip"
        lip: lead.receiverLip
        plugId: lead.receiverPlugKey
        homeSocketId: lead.receiverSocketKey
        outwardSign: -1
        onPressedChanged: if (pressed) lead.activeSide = -1
        Accessible.name: "Receiver EMP IN plug. " + lead.audioNotice
    }
    property int activeSide: 0
    MediaDeckVisualPatchRegistry { id: standaloneMotion }

    component LinkedEmpressPlug: MediaDeckJackPullArea {
        id: plug
        required property point lip
        required property int outwardSign
        required property string plugId
        required property string homeSocketId
        readonly property var homeRow: lead.patchRegistry?.current(homeSocketId) ?? null
        readonly property bool hasFit: lead.patchRegistry?.hasFit(plugId) === true
        readonly property var fittedRow: lead.patchRegistry?.liveFit(plugId) ?? null
        property var guide: null
        property var magnet: null
        property real parkedAngle: homeAngle
        property bool parked: false
        property bool launcherFallback: false
        property bool launcherAtPickup: false
        property var launcherRouteAtPickup: null
        readonly property var heldLauncherRoute: pressed ? launcherRouteAtPickup : null
        property bool hasPickupSeat: false
        property real pickupAngle: homeAngle
        property point parkedSeat
        property var parkedScreen: null
        readonly property bool parkedHere: parked && parkedScreen === lead.sourceScreen && lead.pointOnOutput(parkedSeat)
        property point pressSeat
        property point movingSeat
        property point movingPointer
        readonly property bool homeExposed: outwardSign > 0 ? lead.sameOutput && lead.pointOnOutput(lead.appLip)
            : lead.receiverMountExposed && !lead.receiverCoveredByApp
        readonly property bool homeSnap: pulled && !launcherFallback && homeExposed && !homeBlocked && nearHome(movingPointer)
        readonly property bool homeBlocked: outwardSign > 0 ? !lead.appHomeAvailable : !lead.receiverHomeAvailable
        function nearHome(pointer) {
            return Math.min(Math.hypot(pointer.x - lip.x, pointer.y - lip.y),
                Math.hypot(movingSeat.x - mountSeat.x, movingSeat.y - mountSeat.y)) <= 12;
        }
        readonly property var tracker: lead.patchRegistry ?? standaloneMotion
        readonly property real homeAngle: outwardSign === 1 ? -90 : 90
        readonly property real baseAngle: fittedRow?.angle ?? (parked && !launcherFallback ? parkedAngle : homeAngle)
        readonly property real neckDepth: (JackDimensions.barrelLength - 1) * lead.scaleFactor
        property var motion: null
        property real aimTarget: baseAngle
        property real drawAngle: aimTarget
        Behavior on drawAngle {
            enabled: plug.pressed && plug.motion !== null
            RotationAnimation { duration: 92; direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic }
        }
        readonly property var homeGuide: !launcherFallback && homeExposed && !homeBlocked
            ? (homeRow ?? {point: lip, jointPoint: lip, angle: homeAngle}) : null
        readonly property real angle: pulled
            ? tracker.contactAngle(homeSnap ? homeGuide : magnet, drawAngle) : baseAngle
        readonly property point outward: tracker.normal(angle)
        readonly property point mountSeat: Qt.point(lip.x - outwardSign * 6 * lead.scaleFactor, lip.y)
        readonly property point restingSeat: launcherFallback
            ? Qt.point(lead.closedAppLooseTail.b.x - 42 * lead.scaleFactor, lead.closedAppLooseTail.b.y)
            : fittedRow ? tracker.fittedSeat(fittedRow, lead.scaleFactor, false)
            : parked ? parkedSeat : mountSeat
        readonly property point neutral: pressed && hasPickupSeat ? pressSeat : restingSeat
        readonly property point paintedSeat: pulled
            ? (homeSnap ? mountSeat : magnet ? tracker.fittedSeat(magnet, lead.scaleFactor, false)
                : tracker.tipForNeck(movingPointer, drawAngle, neckDepth)) : neutral
        readonly property point cordAxis: tracker.normal(angle)
        readonly property point neck: Qt.point(
            paintedSeat.x + cordAxis.x * (JackDimensions.barrelLength - 5) * lead.scaleFactor,
            paintedSeat.y + cordAxis.y * (JackDimensions.barrelLength - 5) * lead.scaleFactor)
        readonly property point restAxis: tracker.normal(pressed && hasPickupSeat ? pickupAngle : baseAngle)
        readonly property real reachX: restAxis.x * lead.plugLength
        readonly property real reachY: restAxis.y * lead.plugLength
        readonly property real halfX: Math.abs(restAxis.y) * lead.plugWidth / 2
        readonly property real halfY: Math.abs(restAxis.x) * lead.plugWidth / 2
        x: neutral.x + Math.min(0, reachX) - halfX
        y: neutral.y + Math.min(0, reachY) - halfY
        width: Math.abs(reachX) + 2 * halfX
        height: Math.abs(reachY) + 2 * halfY
        enabled: pressed || (hasFit ? !!fittedRow : parkedHere
            || (!parked && (outwardSign > 0 ? launcherFallback || lead.appCanGrab : lead.receiverCanGrab)))
        visible: enabled
        pickupAllowed: lead.activeSide === 0 || lead.activeSide === outwardSign
            || !(appGrip.pressed || receiverGrip.pressed)
        pointerSpace: lead.contentItem
        onPullArmed: {
            pressSeat = restingSeat;
            pickupAngle = baseAngle;
            launcherAtPickup = launcherFallback;
            launcherRouteAtPickup = launcherAtPickup ? lead.closedAppLooseTail : null;
            hasPickupSeat = true;
            movingSeat = neutral;
            movingPointer = pullOrigin;
            guide = null;
            magnet = null;
            aimTarget = baseAngle;
            motion = tracker.startingMotion(baseAngle);
        }
        onPullMoved: delta => {
            movingPointer = Qt.point(lead.range(pullOrigin.x + delta.x, 5, lead.sourceScreen.width - 5),
                lead.range(pullOrigin.y + delta.y, 5, lead.sourceScreen.height - 5));
            const state = tracker.stepGrab(motion, delta, movingPointer, {
                depth: neckDepth, plug: plugId, home: homeGuide,
                previousGuide: guide, kind: "cable", canFit: !!lead.patchRegistry
            });
            motion = state.motion;
            guide = state.guide;
            aimTarget = state.angle;
            if (lead.leasedStream) lead.stopAudio();
            movingSeat = Qt.point(lead.range(pressSeat.x + delta.x, 8 + (outwardSign < 0 ? width : 0),
                lead.sourceScreen.width - 8 - (outwardSign > 0 ? width : 0)),
                lead.range(pressSeat.y + delta.y, height / 2 + 4, lead.sourceScreen.height - height / 2 - 4));
            magnet = tracker.grabCandidate(plugId, state.contact, 14, "cable",
                !!lead.patchRegistry && !homeSnap);
        }
        onPullEnded: (position,dropped) => {
            const target = magnet;
            const freeAngle = drawAngle;
            guide = null;
            magnet = null;
            motion = null;
            hasPickupSeat = false;
            launcherRouteAtPickup = null;
            if (!dropped) return;
            if (launcherAtPickup && !target) {
                const face = lead.appLauncherFace;
                if (position.y <= face.y + face.height + 10
                        && Math.hypot(position.x - face.x - face.width/2, position.y - face.y - face.height) <= 25)
                    return;
            }
            // A foreign plug keeps its claim. Returning our head to an
            // occupied mouth leaves it beside the case, never on top of it.
            const returnsHome = homeExposed && nearHome(position);
            const fitted = !returnsHome && !!target
                && lead.patchRegistry?.attach(plugId, target.id, "cable") === true;
            if (!fitted) lead.patchRegistry?.detach(plugId);
            parkedScreen = lead.sourceScreen;
            parked = fitted || homeBlocked || !returnsHome;
            parkedAngle = freeAngle;
            parkedSeat = homeBlocked && returnsHome
                ? Qt.point(lead.range(lip.x + outwardSign * (width + 14), width + 8,
                            lead.sourceScreen.width - width - 8),
                           lead.range(lip.y + height, height / 2 + 4, lead.sourceScreen.height - height / 2 - 4))
                : tracker.tipForNeck(movingPointer, freeAngle, neckDepth);
            if (!launcherAtPickup && !parked && lead.fullPatch) lead.tryAudioReseat();
        }
        MediaDeckMovingCableHead {
            objectName: plug.objectName + "Art"
            tip: Qt.point(plug.paintedSeat.x - plug.x, plug.paintedSeat.y - plug.y)
            angle: plug.angle
            barrelScale: lead.scaleFactor
            tipVisible: plug.pulled ? !(plug.homeSnap || plug.magnet)
                : !plug.fittedRow && (plug.parked || plug.launcherFallback)
            readonly property bool attachedMateHeld: lead.fullPatch && !plug.parked && !plug.pulled
                && (plug.outwardSign === 1 ? (lead.appHomeAvailable && receiverGrip.pulled)
                                          : (lead.receiverHomeAvailable && appGrip.pulled))
            held: plug.pressed || plug.pulled || attachedMateHeld
            hovered: plug.containsMouse && !held
        }
    }
}
