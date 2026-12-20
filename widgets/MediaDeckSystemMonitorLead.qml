import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions
import "MediaDeckCordGeometry.js" as CordGeometry

// Artwork only. SYS and Weather use the same cross-window plug and lead.
PanelWindow {
    id: overlay
    objectName: weatherLink ? "mediaDeckWeatherRadioLead" : "mediaDeckSystemMonitorLead"
    property bool weatherLink: false
    property bool launcherRevealRequested: false
    required property var deckWindow
    required property var mixerWindow
    // Rectangles describe the real painted faces in source-output coordinates.
    property var dockScreen: null
    property real dockTopReservation: 0
    property rect mixerLauncherFace: Qt.rect(0, 0, 0, 0)
    property rect alternateLauncherFace: Qt.rect(0, 0, 0, 0)
    property rect deckLauncherFace: Qt.rect(0, 0, 0, 0)
    readonly property rect deckChassis: deckWindow?.externalCordChassis ?? Qt.rect(0, 0, 0, 0)

    readonly property var sourceScreen: deckWindow?.screen ?? null
    function topReservationFor(panel) {
        return panel && dockScreen && panel.screen === dockScreen && panel.exclusionMode !== ExclusionMode.Ignore
            ? Math.max(0, dockTopReservation) : 0;
    }

    function fromLayerSpace(point, topReservation) {
        return point.x >= 0 && point.y >= 0 ? Qt.point(point.x, point.y + topReservation) : point;
    }

    // These jacks publish margin-relative coordinates. Their compositor
    // surfaces are below the top dock's reservation; our overlay ignores
    // that reservation. The deck uses the same offset for its picked-up
    // barrel so the one cord keeps meeting it in either state.
    readonly property bool modernDeck: !!deckWindow && ("desktopTopReservation" in deckWindow)
    readonly property real deckTopReservation: modernDeck ? deckWindow.desktopTopReservation : 0
    readonly property point seatedTipPoint: fromLayerSpace(
        (weatherLink ? deckWindow?.weatherRadioLeadMouthPoint : deckWindow?.systemMonitorJackPoint)
            ?? Qt.point(-1, -1), deckTopReservation)
    readonly property point plugMouthPoint: fromLayerSpace(
        (weatherLink ? deckWindow?.weatherRadioLeadMouthPoint : deckWindow?.systemMonitorLeadMouthPoint)
            ?? Qt.point(-1, -1), deckTopReservation)
    readonly property point mixerPoint: fromLayerSpace(
        (weatherLink ? mixerWindow?.weatherRadioPatchJackPoint : mixerWindow?.systemMonitorJackPoint)
            ?? Qt.point(-1, -1), modernDeck ? topReservationFor(mixerWindow) : 0)
    readonly property var reportedMixerJointPoint: weatherLink ? mixerWindow?.weatherRadioPatchJackLipPoint
        : mixerWindow?.systemMonitorJackLipPoint
    readonly property point mixerJointPoint: reportedMixerJointPoint
        ? fromLayerSpace(reportedMixerJointPoint, modernDeck ? topReservationFor(mixerWindow) : 0)
        : Qt.point(mixerPoint.x - 5.4, mixerPoint.y)
    function pointOnSource(point) {
        return !!sourceScreen && point.x >= 4 && point.y >= 4
            && point.x < sourceScreen.width && point.y < sourceScreen.height;
    }
    // Both remote leads offer the same neutral mechanical fitting as deck leads.
    readonly property var patchRegistry: deckWindow?.patchRegistry ?? null
    readonly property string plugKey: weatherLink ? "weather:radio-plug" : "apollo:system-plug"
    readonly property string socketKey: weatherLink ? "weather:radio-out" : "apollo:system-monitor"
    readonly property bool hasFit: patchRegistry?.hasFit(plugKey) === true
    readonly property var fittedSocket: patchRegistry?.liveFit(plugKey) ?? null
    readonly property bool fitted: !!fittedSocket
    readonly property var fitRetreat: patchRegistry?.retreatFor(plugKey) ?? null
    readonly property bool homeAvailable: !(patchRegistry?.reservedBy(socketKey) ?? "")
    readonly property real currentAngle: mixerPlugPulled
        ? (patchRegistry?.contactAngle(mixerGrip.magnet, mixerGrip.drawAngle) ?? mixerGrip.drawAngle)
        : fitted ? fittedSocket.angle : 90
    readonly property point plugAxis: patchRegistry?.normal(currentAngle) ?? Qt.point(-1, 0)
    readonly property point sourceAxis: tuckedSource ? reportedSourceRetreat.axis : (weatherLink ? deckWindow?.weatherRadioPlugAxis
        : deckWindow?.systemMonitorPlugAxis) ?? Qt.point(0, -1)
    readonly property var restingPose: patchRegistry?.pose({point: restingMixerSeat,
        angle: fitted ? fittedSocket.angle : 90}, plugHeadWidth, plugHeadLength) ?? null
    Binding {
        target: overlay.deckWindow
        property: overlay.weatherLink ? "weatherPatchSocket" : "apolloPatchSocket"
        when: !!target && ("patchRegistry" in target)
        value: ({
            id: overlay.socketKey, home: overlay.plugKey,
            point: overlay.mixerPoint,
            jointPoint: overlay.mixerJointPoint,
            retreatPoint: overlay.targetRetreat,
            retreatAxis: Qt.point(0, 1),
            angle: 90, role: overlay.weatherLink ? "out" : "control",
            visible: overlay.mixerOnSource && overlay.hasMixerPlug && overlay.pointOnSource(overlay.mixerPoint),
            occupant: mixerGrip.parked ? "" : overlay.plugKey
        })
    }
    readonly property bool useMouth: pointOnSource(plugMouthPoint)
    readonly property point mountedSourcePoint: useMouth ? plugMouthPoint : seatedTipPoint
    readonly property var reportedSourceRetreat: weatherLink ? deckWindow?.weatherRadioLeadRetreat
        : deckWindow?.systemMonitorLeadRetreat
    readonly property bool sourceVisible: deckWindow?.menuOpen === true && pointOnSource(mountedSourcePoint)
    readonly property bool tuckedSource: !sourceVisible && deckWindow?.menuOpen === true
        && !!reportedSourceRetreat && pointOnSource(reportedSourceRetreat.point)
    readonly property point sourcePoint: tuckedSource ? reportedSourceRetreat.point : mountedSourcePoint
    readonly property bool sourceReachable: sourceVisible || tuckedSource
    // Do not retire the local stub until the seamless replacement is mapped.
    readonly property bool paintsFromMouth: (weatherLink || useMouth) && canReach && backingWindowVisible
    readonly property bool mixerOnSource: !!sourceScreen && mixerWindow?.screen === sourceScreen
        && mixerWindow?.menuOpen === true
    property real lastOpenPlugScale: 0
    readonly property real observedPlugScale: deckWindow?.sharedJackScale ?? JackDimensions.normalScale
    onObservedPlugScaleChanged: if (sourceVisible) lastOpenPlugScale = observedPlugScale
    readonly property real plugScale: !sourceVisible && lastOpenPlugScale > 0 ? lastOpenPlugScale : observedPlugScale
    Binding {
        target: overlay.mixerWindow
        property: "jackVisualScale"
        when: !!target && "jackVisualScale" in target && target.screen === overlay.sourceScreen
        value: overlay.plugScale
    }
    readonly property real plugHeadLength: JackDimensions.barrelLength * plugScale
    readonly property real plugHeadWidth: JackDimensions.barrelSpan * plugScale
    readonly property bool hasMixerPlug: weatherLink || mixerWindow?.systemMonitorRemovablePlug === true
    readonly property point homeMixerSeat: reportedMixerJointPoint && hasMixerPlug
        ? (patchRegistry?.fittedSeat({point: mixerPoint, jointPoint: mixerJointPoint, angle: 90}, plugScale, false)
            ?? Qt.point(mixerJointPoint.x + 6 * plugScale, mixerJointPoint.y))
        : mixerPoint
    readonly property point dockedMixerMouth: Qt.point(homeMixerSeat.x
        - (hasMixerPlug ? plugHeadLength - plugScale : 0), homeMixerSeat.y)
    // When the jack can be approached from the left, retain the actual Mixer endpoint.
    readonly property bool sourcePlugLoose: weatherLink ? deckWindow?.weatherRadioPlugLoose === true
        : deckWindow?.systemMonitorPlugLoose === true
    readonly property bool sourcePlugInHand: weatherLink ? deckWindow?.weatherRadioPlugInHand === true
        : deckWindow?.systemMonitorPlugInHand === true
    readonly property bool freeRun: mixerGrip.parked || mixerPlugPulled || sourcePlugLoose || sourcePlugInHand
    readonly property bool tuckedRemoteSeat: tuckedSource && (mixerPlugPulled
        || (mixerGrip.launcherParked && pointOnSource(mixerGrip.launcherSeat))
        || (mixerGrip.parked && pointOnSource(mixerGrip.beltSeat)))
    readonly property bool directRoute: sourceReachable && (hasFit
        ? (fitted || mixerPlugPulled)
        : (tuckedRemoteSeat || (mixerOnSource && mixerGrip.parked) || (mixerOnSource && mixerPlugPulled)
            || (homeAvailable && mixerOnSource && pointOnSource(mixerPoint)
                && (deckChassis.width > 0 || freeRun || (dockedMixerMouth.x >= sourcePoint.x + (hasMixerPlug ? 12 : 22)
                    && (weatherLink || sourcePoint.y >= mixerPoint.y + 12))))))
    readonly property bool remoteHasClaim: hasFit
    readonly property bool remoteLoose: mixerGrip.parked && !remoteHasClaim
    readonly property bool sourceHasClaim: patchRegistry?.hasFit(sourceHeadName) === true
    // Only a visible seated endpoint gets the opposite-head accent.
    readonly property bool lightsSourceMate: sourceVisible && mixerPlugPulled && directRoute && !sourcePlugInHand
        && (!sourcePlugLoose || (sourceHasClaim && !!patchRegistry?.liveFit(sourceHeadName)))
    readonly property bool remoteSocketLive: mixerPlugVisible && !mixerGrip.parked && !fitted
        && (weatherLink ? mixerWindow?.weatherPatchLevelLight : mixerWindow?.systemMonitorLevelLight) === "live"
    readonly property bool lightsRemoteMate: sourcePlugInHand && mixerPlugVisible && !mixerPlugPulled
        && (!mixerGrip.parked || fitted) && (fitted || (mixerOnSource && homeAvailable))
    readonly property bool sourceLooseForAction: sourcePlugLoose && !sourceHasClaim
    readonly property string sourceHeadName: weatherLink ? deckWindow?.weatherRadioJack?.objectName ?? ""
        : deckWindow?.systemMonitorJackName ?? ""
    readonly property bool traceActive: traceTimer.running
    Timer { id: traceTimer; interval: 760 }
    Binding {
        target: overlay.deckWindow
        property: overlay.weatherLink ? "weatherExternalCordAction" : "systemExternalCordAction"
        when: !!target && ("systemExternalCordAction" in target)
        value: overlay
    }
    function actionAvailable(fromRemote) {
        return sourceVisible && directRoute && mixerPlugVisible && deckWindow?.looseCordInputHot
            && !sourcePlugInHand && !mixerPlugPulled && (fromRemote ? !remoteLoose : !sourceLooseForAction)
            && (!remoteHasClaim || fittedSocket?.visible === true)
            && (!sourceHasClaim || patchRegistry?.fitted(sourceHeadName)?.visible === true);
    }
    function cordAction(fromRemote) {
        if (!actionAvailable(fromRemote)) return;
        traceTimer.stop();
        if (sourceLooseForAction && fromRemote) {
            // Park beside the cable exit, never over the still-seated tip.
            deckWindow.retractExternalCordHead(sourceHeadName,
                Qt.point(movingMixerMouth.x - plugHeadWidth - 9, movingMixerMouth.y + 10));
        } else if (remoteLoose && !fromRemote) {
            const target = mixerGrip.confined(sourcePoint.x + mixerGrip.width + 18,
                sourcePoint.y + mixerGrip.height * .75);
            mixerGrip.beginReturn(target);
        } else {
            traceTimer.restart();
        }
    }
    readonly property bool underOpenDeck: directRoute && !tuckedSource && !freeRun && !hasFit && homeAvailable
        && deckChassis.width > 0 && Math.hypot(sourcePoint.x - mixerPoint.x, sourcePoint.y - mixerPoint.y) > 36
    readonly property bool verifiedHomePair: sourceVisible && directRoute && !freeRun && !hasFit && homeAvailable
        && mixerOnSource && pointOnSource(mixerPoint)
    property string lastPairOutput: ""
    onVerifiedHomePairChanged: if (verifiedHomePair) lastPairOutput = sourceScreen?.name ?? ""
    readonly property bool sameDockOutput: !!sourceScreen && dockScreen === sourceScreen
    readonly property var closedPairRoute: deckWindow?.menuOpen !== true && mixerWindow?.menuOpen !== true
        && hasMixerPlug && homeAvailable && !hasFit && !freeRun && sameDockOutput
        && (!mixerWindow?.screen || mixerWindow.screen === sourceScreen)
        && lastPairOutput !== "" && lastPairOutput === sourceScreen?.name
        ? CordGeometry.launcherRun(deckLauncherFace, mixerLauncherFace, sourceScreen) : null

    // A seated head does not move when Hi-Fi closes. Only its far run
    // disappears under the launcher. A loose head visually retracts on close
    // and reverses on reopen; its parked point and reservation are untouched.
    readonly property bool closingToHost: deckWindow?.menuOpen !== true
        && mixerOnSource && hasMixerPlug && pointOnSource(homeMixerSeat)
        && !hasFit && homeAvailable
    readonly property bool localizing: closingToHost && (mixerGrip.parked || sourcePlugLoose)
    property real returnProgress: localizing ? 1 : 0
    Behavior on returnProgress { NumberAnimation { duration: 210; easing.type: Easing.InOutCubic } }
    readonly property point hostTuck: Qt.point(homeMixerSeat.x - 4 * plugScale,
        homeMixerSeat.y + Math.max(20, 24 * plugScale))
    readonly property point closedSeat: mixerGrip.parked
        ? Qt.point(homeMixerSeat.x - plugHeadLength * .38, hostTuck.y) : homeMixerSeat
    readonly property point drawnSeat: returnProgress <= 0 || !mixerGrip.parked || mixerPlugPulled
        ? movingMixerSeat : Qt.point(movingMixerSeat.x + (closedSeat.x - movingMixerSeat.x) * returnProgress,
            movingMixerSeat.y + (closedSeat.y - movingMixerSeat.y) * returnProgress)
    readonly property var deckDockMouth: sameDockOutput
        ? CordGeometry.launcherMouth(deckLauncherFace, movingMixerMouth, sourceScreen) : null
    property point previousVisibleSource: Qt.point(-1, -1)
    onSourcePointChanged: if (sourceVisible) previousVisibleSource = sourcePoint
    onSourceVisibleChanged: if (sourceVisible) {
        previousVisibleSource = sourcePoint;
        lastOpenPlugScale = observedPlugScale;
    } else {
        traceTimer.stop();
        mixerGrip.finishReturn();
    }
    readonly property point closedSource: {
        if (!localizing) return deckDockMouth
            ? Qt.point(deckDockMouth.point.x, deckDockMouth.point.y) : Qt.point(-1, -1);
        const a = previousVisibleSource, b = hostTuck;
        return !pointOnSource(a) ? b : Qt.point(a.x + (b.x - a.x) * returnProgress,
            a.y + (b.y - a.y) * returnProgress);
    }
    readonly property bool paintsClosed: closingToHost && pointOnSource(closedSource)
    readonly property bool paintsPlug: mixerPlugVisible || paintsClosed
    readonly property bool mixerPlugVisible: (directRoute || !!providerLooseTail) && hasMixerPlug
    readonly property bool mixerPlugPulled: mixerGrip.pulled
    readonly property point restingMixerSeat: fitted ? patchRegistry.fittedSeat(fittedSocket, plugScale, false)
        : hasFit ? Qt.point(-1, -1) : tuckedRemoteSeat && mixerGrip.launcherParked
            ? mixerGrip.launcherSeat : providerLooseTail
            ? (mixerGrip.launcherParked ? mixerGrip.launcherSeat
                : Qt.point(providerLooseTail.b.x + mixerGrip.neckDepth, providerLooseTail.b.y))
            : mixerGrip.parked ? mixerGrip.beltSeat : homeMixerSeat
    readonly property point movingMixerSeat: mixerPlugPulled
        ? (mixerGrip.magnet ? patchRegistry.fittedSeat(mixerGrip.magnet, plugScale, false) : mixerGrip.dragSeat)
        : restingMixerSeat
    readonly property point movingMixerMouth: Qt.point(drawnSeat.x + plugAxis.x * (hasMixerPlug ? plugHeadLength - plugScale : 0),
        drawnSeat.y + plugAxis.y * (hasMixerPlug ? plugHeadLength - plugScale : 0))
    Binding {
        target: overlay.deckWindow
        property: overlay.weatherLink ? "weatherCableOtherSeat" : "sysCableOtherSeat"
        when: !!target && ("sysCableOtherSeat" in target)
        value: overlay.mixerOnSource && !mixerGrip.parked && !mixerGrip.pulled
            ? overlay.mixerPoint : Qt.point(-1, -1)
    }
    Binding {
        target: overlay.mixerWindow
        property: "systemMonitorSharedStrip"
        when: !overlay.weatherLink && !!target && ("systemMonitorSharedStrip" in target)
        value: overlay.mixerOnSource && overlay.sourceVisible && !overlay.sourcePlugLoose
            && !overlay.sourcePlugInHand && !mixerGrip.parked && !mixerGrip.pulled && !overlay.fitted
            ? overlay.deckWindow?.px6ChannelSurface ?? null : null
    }
    Binding {
        target: overlay.mixerWindow
        property: "patchPlugUnseated"
        when: !!target && ("patchPlugUnseated" in target)
        value: mixerGrip.parked || mixerGrip.pulled
    }

    function underside(face) {
        if (!sourceReachable || dockScreen !== sourceScreen || face.width < 16 || face.height <= 0)
            return Qt.point(-1, -1);
        const bottom = face.y + face.height;
        if (bottom < 4 || bottom >= sourceScreen.height || sourcePoint.y < bottom + 4)
            return Qt.point(-1, -1);
        // Pick the nearest point on the flat underside, clear of the curved corners.
        const left = Math.max(4, face.x + 8);
        const right = Math.min(sourceScreen.width - 4, face.x + face.width - 8);
        if (right < left) return Qt.point(-1, -1);
        return Qt.point(Math.max(left, Math.min(right, sourcePoint.x)), bottom);
    }

    readonly property var providerDockMouth: mixerWindow?.menuOpen !== true && sameDockOutput
        && !freeRun && !hasFit && homeAvailable
        ? CordGeometry.launcherMouth(mixerLauncherFace, sourcePoint, sourceScreen) : null
    readonly property point fallbackPoint: {
        if (mixerWindow?.menuOpen !== true && (hasFit || !homeAvailable || freeRun)) return Qt.point(-1, -1);
        if (providerDockMouth) return Qt.point(providerDockMouth.point.x, providerDockMouth.point.y);
        const launcher = underside(mixerLauncherFace);
        // If the open Mixer is sitting in front of its volume launcher, use
        // the alternate face rather than running the cable over the panel.
        if (launcher.x >= 0 && (!mixerOnSource || mixerPoint.x < 0 || launcher.x < mixerPoint.x))
            return launcher;
        return underside(alternateLauncherFace);
    }
    // Provider geometry for a hidden seat must not depend on whether this
    // provider's own plug happens to be visible or connected.
    readonly property point targetRetreat: {
        if (!sourceScreen || dockScreen !== sourceScreen)
            return Qt.point(-1, -1);
        const face = mixerLauncherFace.width >= 16 && mixerLauncherFace.height > 0
            ? mixerLauncherFace : alternateLauncherFace;
        const mouth = Qt.point(face.x + face.width / 2, face.y + face.height);
        return face.width >= 16 && face.height > 0 && pointOnSource(mouth) ? mouth : Qt.point(-1, -1);
    }
    // An absent provider must not mint a new dangling handle when the
    // deck-side plug is lifted. Keep the run at its hidden launcher (or
    // screen edge); an explicitly parked/held Apollo mate is still real.
    readonly property var hiddenHeldEnd: sourceVisible && (sourcePlugInHand || sourcePlugLoose) && !directRoute
        && (weatherLink || !(mixerGrip.parked || mixerGrip.launcherParked || mixerPlugPulled))
        ? hasFit && fitRetreat ? fitRetreat
            : !hasFit && homeAvailable && pointOnSource(targetRetreat)
                ? {point: targetRetreat, axis: Qt.point(0, 1)}
                : CordGeometry.unknownEnd(sourcePoint, sourceScreen.width, sourceScreen.height)
        : null
    readonly property var tuckedEdge: tuckedSource && !directRoute && !hasFit && homeAvailable
        && fallbackPoint.x < 0 ? {point: Qt.point(sourceScreen.width - 1, sourcePoint.y), axis: Qt.point(-1, 0)} : null
    readonly property point destinationPoint: directRoute ? movingMixerMouth
        : hiddenHeldEnd ? Qt.point(hiddenHeldEnd.point.x, hiddenHeldEnd.point.y)
        : hasFit ? fitRetreat?.point ?? Qt.point(-1, -1)
            : tuckedEdge?.point ?? fallbackPoint
    readonly property bool canReach: sourceReachable && destinationPoint.x >= 0

    readonly property var providerLooseTail: deckWindow?.menuOpen === true
        && mixerWindow?.menuOpen !== true && sameDockOutput && !canReach && !tuckedSource
        && hasMixerPlug && !hasFit
        ? CordGeometry.launcherTail(mixerLauncherFace, sourceScreen) : null

    screen: sourceScreen
    visible: canReach || paintsClosed || !!closedPairRoute || !!providerLooseTail
    anchors { top: true; left: true; bottom: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        id: plugMask
        // The cable and its soft bends remain entirely click-through. Only
        // the open Mixer plug's original plastic silhouette is interactive.
        readonly property bool otherAngle: overlay.fitted && overlay.fittedSocket.angle !== 90
        x: Math.floor(mixerGrip.x + (otherAngle ? 0 : 15 * overlay.plugScale))
        y: Math.floor(mixerGrip.y + (otherAngle ? 0 : 3 * overlay.plugScale))
        width: mixerGrip.enabled ? Math.ceil(otherAngle ? mixerGrip.width : 26 * overlay.plugScale) : 0
        height: mixerGrip.enabled ? Math.ceil(otherAngle ? mixerGrip.height : 24 * overlay.plugScale) : 0
        Region {
            x: Math.floor(mixerGrip.x + overlay.plugScale)
            y: Math.floor(mixerGrip.y + 10 * overlay.plugScale)
            width: mixerGrip.enabled && !plugMask.otherAngle ? Math.ceil(14 * overlay.plugScale) : 0
            height: mixerGrip.enabled ? Math.ceil(10 * overlay.plugScale) : 0
            intersection: Intersection.Combine
        }
    }

    MediaDeckRubberLead {
        objectName: overlay.weatherLink ? "mediaDeckWeatherRadioCablePaint" : "mediaDeckSystemMonitorCablePaint"
        startScale: (overlay.weatherLink ? overlay.deckWindow?.weatherRadioJackScale : overlay.deckWindow?.systemMonitorJackScale) ?? 1
        endScale: overlay.plugScale
        traceMagenta: (overlay.traceActive && overlay.directRoute)
            || (overlay.launcherRevealRequested && !overlay.freeRun
                && (!!overlay.closedPairRoute || overlay.paintsClosed || overlay.verifiedHomePair
                    || (overlay.hasFit && overlay.directRoute && overlay.fitted)))
        heldEnd: overlay.sourcePlugInHand ? 1 : overlay.mixerPlugPulled ? -1 : 0
        startGlow: overlay.closedPairRoute || overlay.tuckedSource ? "transparent" : (overlay.weatherLink ? overlay.deckWindow?.weatherRadioCordGlow
            : overlay.deckWindow?.systemMonitorCordGlow) ?? "transparent"
        endGlow: !overlay.mixerPlugVisible ? "transparent"
            : mixerGrip.pressed || mixerGrip.pulled ? Colors.magenta
            : overlay.remoteSocketLive ? Colors.green : "transparent"
        // Join beneath a few units of opaque strain relief, not at the last
        // antialiased pixel of the SVG. This leaves the sockets, bends and
        // launcher fallbacks alone, and stays joined with either plug in hand.
        hiddenByCase: overlay.deckChassis.width > 0 && !overlay.freeRun && !overlay.fitted
            ? Qt.rect(overlay.deckChassis.x - x, overlay.deckChassis.y - y,
                overlay.deckChassis.width, overlay.deckChassis.height) : Qt.rect(0, 0, 0, 0)
        hiddenCaseCorner: overlay.deckWindow?.externalCordChassisCorner ?? 0
        readonly property point sourceJoin: overlay.paintsClosed ? overlay.closedSource : overlay.tuckedSource ? overlay.sourcePoint : overlay.useMouth
            ? Qt.point(overlay.sourcePoint.x - 4 * startScale * overlay.sourceAxis.x,
                overlay.sourcePoint.y - 4 * startScale * overlay.sourceAxis.y) : overlay.sourcePoint
        readonly property point destinationJoin: overlay.paintsClosed || (overlay.directRoute && overlay.hasMixerPlug)
            ? Qt.point(overlay.movingMixerMouth.x - 4 * endScale * overlay.plugAxis.x,
                overlay.movingMixerMouth.y - 4 * endScale * overlay.plugAxis.y) : overlay.destinationPoint
        // Both endpoints have already been normalized to this output, no
        // matter which layer shell/window supplied their coordinates.
        readonly property var geometry: overlay.closedPairRoute ?? (overlay.providerLooseTail
            ? CordGeometry.solve(overlay.providerLooseTail.a, Qt.point(0, 1),
                overlay.movingMixerMouth, overlay.plugAxis) : null) ?? (overlay.underOpenDeck
            ? CordGeometry.underCase(sourceJoin, overlay.sourceAxis, destinationJoin, overlay.plugAxis, overlay.deckChassis)
            : overlay.paintsClosed
                ? CordGeometry.solve(sourceJoin, overlay.localizing ? Qt.point(0, 1) : overlay.deckDockMouth?.outward,
                    destinationJoin, overlay.plugAxis)
                : overlay.canReach ? CordGeometry.solve(sourceJoin, overlay.sourceAxis, destinationJoin,
                    overlay.directRoute ? overlay.plugAxis
                        : overlay.hiddenHeldEnd?.axis ?? overlay.fitRetreat?.axis ?? overlay.tuckedEdge?.axis ?? overlay.providerDockMouth?.outward ?? Qt.point(0, 1)) : null)
        readonly property var extents: CordGeometry.bounds(geometry, 8 + 3 * Math.max(startScale, endScale))
        x: extents.x
        y: extents.y
        width: extents.width
        height: extents.height
        run: CordGeometry.svg(geometry, x, y)
    }

    Item {
        id: mixerPlug
        objectName: overlay.weatherLink ? "weatherStationRemovableRadioPlug" : "apolloMixerRemovableSystemPlug"
        readonly property var paintPose: overlay.patchRegistry?.pose({point: overlay.drawnSeat,
            angle: overlay.currentAngle}, overlay.plugHeadWidth, overlay.plugHeadLength) ?? null
        width: paintPose?.width ?? overlay.plugHeadLength
        height: paintPose?.height ?? overlay.plugHeadWidth
        x: paintPose?.x ?? (overlay.drawnSeat.x - width)
        y: paintPose?.y ?? (overlay.drawnSeat.y - height / 2)
        visible: overlay.paintsPlug
        Item {
            width: JackDimensions.barrelSpan
            height: JackDimensions.barrelLength
            x: overlay.drawnSeat.x - mixerPlug.x - width / 2
            y: overlay.drawnSeat.y - mixerPlug.y
            transform: [
                Scale { origin.x: 15; origin.y: 0; xScale: overlay.plugScale; yScale: xScale },
                Rotation { origin.x: 15; origin.y: 0; angle: overlay.currentAngle }
            ]
            MediaDeckJackContactPin {
                id: mixerPlugPin
                objectName: overlay.weatherLink ? "weatherStationPulledRadioPlugContactPin" : "apolloMixerPulledSystemPlugContactPin"
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: (overlay.mixerPlugPulled || mixerGrip.parked || !!overlay.providerLooseTail)
                    && !mixerGrip.magnet && !overlay.fitted
            }
            MediaDeckJackBarrel {
                objectName: overlay.weatherLink ? "weatherStationRadioPlugBarrel" : "apolloMixerSystemPlugBarrel"
                grainObjectName: overlay.weatherLink ? "weatherStationRadioPlugGrain" : "apolloMixerSystemPlugGrain"
                anchors.fill: parent
                liveExit: overlay.remoteSocketLive && !mixerGrip.pressed && !overlay.mixerPlugPulled
                    && !overlay.lightsRemoteMate && !overlay.traceActive
            }
            MediaDeckJackAccent {
                objectName: "apolloMixerPulledSystemPlugAccent"
                anchors.fill: parent
                visible: mixerGrip.pressed || overlay.mixerPlugPulled || overlay.traceActive || overlay.lightsRemoteMate
                pressedPaint: true
            }
        }
    }

    MediaDeckJackPullArea {
        id: mixerGrip
        objectName: overlay.weatherLink ? "weatherStationRadioPlugDrag" : "apolloMixerSystemPlugDrag"
        x: overlay.restingPose?.x ?? (overlay.restingMixerSeat.x - width)
        y: overlay.restingPose?.y ?? (overlay.restingMixerSeat.y - height / 2)
        width: overlay.restingPose?.width ?? overlay.plugHeadLength
        height: overlay.restingPose?.height ?? overlay.plugHeadWidth
        enabled: overlay.mixerPlugVisible && (!overlay.fitted || overlay.fittedSocket.visible === true)
        pointerSpace: overlay.contentItem
        cordMiddleAvailable: overlay.actionAvailable(true)
        onCordMiddleClicked: overlay.cordAction(true)
        Accessible.name: overlay.weatherLink ? "Weather Station radio plug" : "Apollo Mixer system-monitor plug"
        property bool parked: false
        property point parkedSeat
        property bool launcherParked: false
        property point launcherSeat
        property var beltTrip: null
        property real beltProgress: 0
        readonly property point beltSeat: beltTrip
            ? Qt.point(beltTrip.a.x + (beltTrip.b.x - beltTrip.a.x) * beltProgress,
                beltTrip.a.y + (beltTrip.b.y - beltTrip.a.y) * beltProgress) : parkedSeat
        function finishReturn() {
            if (!beltTrip) return;
            const point = beltSeat;
            beltPull.stop();
            parkedSeat = point;
            beltTrip = null;
        }
        function beginReturn(target) {
            if (!overlay.remoteLoose || mixerGrip.pulled) return;
            finishReturn();
            beltProgress = 0;
            beltTrip = {a: parkedSeat, b: target};
            beltPull.restart();
        }
        NumberAnimation {
            id: beltPull
            target: mixerGrip
            property: "beltProgress"
            from: 0
            to: 1
            duration: 130
            easing.type: Easing.OutCubic
            onFinished: mixerGrip.finishReturn()
        }
        property point pressSeat
        property point handPointer
        property point nativeSeat
        property bool neckGuideActive: false
        property var seatTip: null
        readonly property real neckDepth: overlay.plugHeadLength - overlay.plugScale
        readonly property point dragSeat: seatTip ?? (neckGuideActive && overlay.patchRegistry
            ? overlay.patchRegistry.tipForNeck(handPointer, drawAngle, neckDepth)
            : nativeSeat)
        property var magnet: null
        property var motion: null
        property var guide: null
        property real aimTarget: 90
        property real drawAngle: aimTarget
        Behavior on drawAngle {
            enabled: mixerGrip.pressed && mixerGrip.motion !== null
            RotationAnimation { duration: 92; direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic }
        }
        function confined(x,y) {
            const screen = overlay.sourceScreen;
            const tipClearance = Math.max(0, -mixerPlugPin.y) * overlay.plugScale;
            return Qt.point(Math.min(screen.width - tipClearance - 1, Math.max(width + 1, x)),
                Math.min(screen.height - height / 2 - 1, Math.max(height / 2 + 1, y)));
        }
        onPullArmed: {
            traceTimer.stop();
            finishReturn();
            pressSeat = overlay.restingMixerSeat;
            nativeSeat = pressSeat;
            neckGuideActive = false;
            seatTip = null;
            magnet = null;
            guide = null;
            motion = null;
            aimTarget = overlay.fitted ? overlay.fittedSocket.angle : 90;
            motion = overlay.patchRegistry?.startingMotion(aimTarget) ?? null;
        }
        onPullMoved: delta => {
            const next = confined(pressSeat.x + delta.x, pressSeat.y + delta.y);
            const socket = overlay.mixerPoint;
            const pointer = Qt.point(pullOrigin.x + delta.x, pullOrigin.y + delta.y);
            const patch = overlay.patchRegistry;
            let contact = next, angle = 90;
            if (patch && motion) {
                const state = patch.stepGrab(motion, delta, pointer, {
                    depth: neckDepth, plug: overlay.plugKey, home: patch.current(overlay.socketKey),
                    previousGuide: guide, kind: "cable", canFit: true
                });
                motion = state.motion;
                guide = state.guide;
                angle = state.angle;
                contact = state.contact;
            }
            const atHome = overlay.mixerOnSource && overlay.homeAvailable
                && (Math.hypot(contact.x - socket.x, contact.y - socket.y) <= 9
                    || Math.hypot(pointer.x - socket.x, pointer.y - socket.y) <= 9
                    || Math.hypot(next.x - socket.x, next.y - socket.y) <= 9);
            magnet = patch?.grabCandidate(overlay.plugKey, contact, 14, "cable", !atHome) ?? null;
            nativeSeat = next;
            handPointer = pointer;
            neckGuideActive = !!patch;
            seatTip = magnet ? patch.fittedSeat(magnet, overlay.plugScale, false)
                : atHome ? overlay.homeMixerSeat : null;
            aimTarget = magnet?.angle ?? (atHome ? 90 : angle);
        }
        onPullEnded: (position, dropped) => {
            if (!dropped) { magnet = null; return; }
            if (overlay.providerLooseTail && !magnet) {
                const face = overlay.mixerLauncherFace;
                launcherParked = dragSeat.y > face.y + face.height + 10
                    && Math.hypot(dragSeat.x - face.x - face.width/2, dragSeat.y - face.y - face.height) > 25;
                launcherSeat = dragSeat;
                magnet = null;
                return;
            }
            launcherParked = false;
            const socket = overlay.mixerPoint;
            const snapsHome = overlay.mixerOnSource && overlay.homeAvailable && (Math.hypot(dragSeat.x - socket.x, dragSeat.y - socket.y) <= 9
                || Math.hypot(position.x - socket.x, position.y - socket.y) <= 9);
            const source = overlay.sourcePoint;
            // Bringing this tip to its still-attached mate shortens the run,
            // with the removable head left alongside its mate, not under it.
            const retracts = overlay.sourceVisible && !overlay.sourcePlugLoose && !overlay.sourcePlugInHand
                && Math.hypot(position.x - source.x, position.y - source.y) <= 31;
            parkedSeat = retracts ? confined(source.x + width + 18, source.y + height * .75)
                : confined(dragSeat.x, dragSeat.y);
            if (!(magnet && overlay.patchRegistry?.attach(overlay.plugKey, magnet.id, "cable")))
                overlay.patchRegistry?.detach(overlay.plugKey);
            parked = !snapsHome;
            magnet = null;
        }
    }
}
