import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Artwork only. SYS and Weather use the same cross-window plug and lead.
PanelWindow {
    id: overlay
    objectName: weatherLink ? "mediaDeckWeatherRadioLead" : "mediaDeckSystemMonitorLead"
    property bool weatherLink: false
    required property var deckWindow
    required property var mixerWindow
    // Rectangles describe the real painted faces in source-output coordinates.
    property var dockScreen: null
    property real dockTopReservation: 0
    property rect mixerLauncherFace: Qt.rect(0, 0, 0, 0)
    property rect alternateLauncherFace: Qt.rect(0, 0, 0, 0)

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
    readonly property var fittedSocket: patchRegistry?.fitted(plugKey) ?? null
    readonly property bool fitted: fittedSocket?.visible === true
    readonly property bool homeAvailable: !(patchRegistry?.reservedBy(socketKey) ?? "")
    readonly property real currentAngle: mixerPlugPulled ? mixerGrip.drawAngle : fitted ? fittedSocket.angle : 90
    readonly property point plugAxis: patchRegistry?.normal(currentAngle) ?? Qt.point(-1, 0)
    readonly property point sourceAxis: (weatherLink ? deckWindow?.weatherRadioPlugAxis
        : deckWindow?.systemMonitorPlugAxis) ?? Qt.point(0, -1)
    readonly property var restingPose: patchRegistry?.pose({point: restingMixerSeat,
        angle: fitted ? fittedSocket.angle : 90}, plugHeadWidth, plugHeadLength) ?? null
    readonly property var movingPose: patchRegistry?.pose({point: movingMixerSeat,
        angle: mixerPlugPulled ? mixerGrip.magnet?.angle ?? 90 : fitted ? fittedSocket.angle : 90}, plugHeadWidth, plugHeadLength) ?? null
    Binding {
        target: overlay.deckWindow
        property: overlay.weatherLink ? "weatherPatchSocket" : "apolloPatchSocket"
        when: !!target && ("patchRegistry" in target)
        value: ({
            id: overlay.socketKey, home: overlay.plugKey,
            point: overlay.mixerPoint,
            jointPoint: overlay.mixerJointPoint,
            angle: 90, role: overlay.weatherLink ? "out" : "control",
            visible: overlay.mixerOnSource && overlay.hasMixerPlug && overlay.pointOnSource(overlay.mixerPoint),
            occupant: mixerGrip.parked ? "" : overlay.plugKey
        })
    }
    readonly property bool useMouth: pointOnSource(plugMouthPoint)
    readonly property point sourcePoint: useMouth ? plugMouthPoint : seatedTipPoint
    readonly property bool sourceVisible: deckWindow?.menuOpen === true && pointOnSource(sourcePoint)
    // Do not retire the local stub until the seamless replacement is mapped.
    readonly property bool paintsFromMouth: (weatherLink || useMouth) && canReach && backingWindowVisible
    readonly property bool mixerOnSource: !!sourceScreen && mixerWindow?.screen === sourceScreen
        && mixerWindow?.menuOpen === true
    readonly property real plugScale: deckWindow?.sharedJackScale ?? 1
    readonly property real plugHeadLength: 47 * plugScale
    readonly property real plugHeadWidth: 30 * plugScale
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
    readonly property bool directRoute: sourceVisible && ((mixerGrip.parked || mixerPlugPulled)
        || (mixerOnSource && mixerPoint.y >= 4 && mixerPoint.x < sourceScreen.width && mixerPoint.y < sourceScreen.height
            && (freeRun || (dockedMixerMouth.x >= sourcePoint.x + (hasMixerPlug ? 12 : 22)
                && (weatherLink || sourcePoint.y >= mixerPoint.y + 12)))))
    readonly property bool mixerPlugVisible: directRoute && hasMixerPlug
    readonly property bool mixerPlugPulled: mixerGrip.pulled
    readonly property point restingMixerSeat: fitted ? patchRegistry.fittedSeat(fittedSocket, plugScale, false)
        : mixerGrip.parked ? mixerGrip.parkedSeat : homeMixerSeat
    readonly property point movingMixerSeat: mixerPlugPulled
        ? (mixerGrip.magnet ? patchRegistry.fittedSeat(mixerGrip.magnet, plugScale, false) : mixerGrip.dragSeat)
        : restingMixerSeat
    readonly property point movingMixerMouth: Qt.point(movingMixerSeat.x + plugAxis.x * (hasMixerPlug ? plugHeadLength - plugScale : 0),
        movingMixerSeat.y + plugAxis.y * (hasMixerPlug ? plugHeadLength - plugScale : 0))
    Binding {
        target: overlay.deckWindow
        property: overlay.weatherLink ? "weatherCableOtherSeat" : "sysCableOtherSeat"
        when: !!target && ("sysCableOtherSeat" in target)
        value: overlay.mixerOnSource && !mixerGrip.parked && !mixerGrip.pulled
            ? overlay.mixerPoint : Qt.point(-1, -1)
    }
    Binding {
        target: overlay.mixerWindow
        property: "patchPlugUnseated"
        when: !!target && ("patchPlugUnseated" in target)
        value: mixerGrip.parked || mixerGrip.pulled
    }

    function underside(face) {
        if (!sourceVisible || dockScreen !== sourceScreen || face.width < 16 || face.height <= 0)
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

    readonly property point fallbackPoint: {
        const launcher = underside(mixerLauncherFace);
        // If the open Mixer is sitting in front of its volume launcher, use
        // the alternate face rather than running the cable over the panel.
        if (launcher.x >= 0 && (!mixerOnSource || mixerPoint.x < 0 || launcher.x < mixerPoint.x))
            return launcher;
        return underside(alternateLauncherFace);
    }
    readonly property point destinationPoint: directRoute ? movingMixerMouth : fallbackPoint
    readonly property bool canReach: sourceVisible && destinationPoint.x >= 0

    screen: sourceScreen
    visible: canReach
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
        width: overlay.mixerPlugVisible ? Math.ceil(otherAngle ? mixerGrip.width : 26 * overlay.plugScale) : 0
        height: overlay.mixerPlugVisible ? Math.ceil(otherAngle ? mixerGrip.height : 24 * overlay.plugScale) : 0
        Region {
            x: Math.floor(mixerGrip.x + overlay.plugScale)
            y: Math.floor(mixerGrip.y + 10 * overlay.plugScale)
            width: overlay.mixerPlugVisible && !plugMask.otherAngle ? Math.ceil(14 * overlay.plugScale) : 0
            height: overlay.mixerPlugVisible ? Math.ceil(10 * overlay.plugScale) : 0
            intersection: Intersection.Combine
        }
    }

    MediaDeckRubberLead {
        objectName: overlay.weatherLink ? "mediaDeckWeatherRadioCablePaint" : "mediaDeckSystemMonitorCablePaint"
        readonly property real pullMargin: overlay.mixerPlugPulled || overlay.weatherLink ? 68 : 0
        startScale: (overlay.weatherLink ? overlay.deckWindow?.weatherRadioJackScale : overlay.deckWindow?.systemMonitorJackScale) ?? 1
        endScale: overlay.plugScale
        startGlow: (overlay.weatherLink ? overlay.deckWindow?.weatherRadioCordGlow
            : overlay.deckWindow?.systemMonitorCordGlow) ?? "transparent"
        endGlow: !overlay.mixerPlugVisible ? "transparent"
            : mixerGrip.pressed || mixerGrip.pulled ? Colors.magenta
            : !mixerGrip.parked && !overlay.fitted && (overlay.weatherLink ? overlay.mixerWindow?.weatherPatchLevelLight
                : overlay.mixerWindow?.systemMonitorLevelLight) === "live" ? Colors.green : "transparent"
        // Join beneath a few units of opaque strain relief, not at the last
        // antialiased pixel of the SVG. This leaves the sockets, bends and
        // launcher fallbacks alone, and stays joined with either plug in hand.
        readonly property point sourceJoin: overlay.useMouth
            ? Qt.point(overlay.sourcePoint.x - 4 * startScale * overlay.sourceAxis.x,
                overlay.sourcePoint.y - 4 * startScale * overlay.sourceAxis.y) : overlay.sourcePoint
        readonly property point destinationJoin: overlay.directRoute && overlay.hasMixerPlug
            ? Qt.point(overlay.destinationPoint.x - 4 * endScale * overlay.plugAxis.x,
                overlay.destinationPoint.y - 4 * endScale * overlay.plugAxis.y) : overlay.destinationPoint
        x: Math.min(sourceJoin.x, destinationJoin.x) - 4 - pullMargin
        y: Math.min(sourceJoin.y, destinationJoin.y) - 4 - pullMargin
        width: Math.max(0, Math.max(sourceJoin.x, destinationJoin.x) - x + 4)
        height: Math.max(0, Math.max(sourceJoin.y, destinationJoin.y) - y + 4)
        run: {
            if (!overlay.canReach) return "";
            const sx = sourceJoin.x - x;
            const sy = sourceJoin.y - y;
            const dx = destinationJoin.x - x;
            const dy = destinationJoin.y - y;
            if ((overlay.currentAngle !== 90 || overlay.sourceAxis.x !== 0
                    || overlay.sourceAxis.y !== -1) && overlay.directRoute) {
                const approach = 38;
                return "M " + sx + " " + sy + " C " + (sx + approach * overlay.sourceAxis.x)
                    + " " + (sy + approach * overlay.sourceAxis.y)
                    + " " + (dx + approach * overlay.plugAxis.x) + " " + (dy + approach * overlay.plugAxis.y)
                    + " " + dx + " " + dy;
            }
            if (overlay.weatherLink && overlay.directRoute) {
                const lift = Math.max(18, Math.min(60, sy - 6, Math.hypot(dx - sx, dy - sy) * .35));
                const approach = Math.max(18, Math.min(60, Math.abs(dx - sx) * .45));
                return "M " + sx + " " + sy + " C " + sx + " " + (sy - lift)
                    + " " + (dx - approach) + " " + dy + " " + dx + " " + dy;
            }
            if (overlay.freeRun) {
                // The cable leaves SYS upward, and enters the back of the
                // horizontal Mixer barrel even when carried past the source.
                return "M " + sx + " " + sy + " C " + sx + " " + (sy - 55)
                    + " " + (dx - 55) + " " + dy + " " + dx + " " + dy;
            }
            if (overlay.directRoute) {
                const bend = Math.min(16, sy - dy - 2, dx - sx);
                return "M " + sx + " " + sy + " V " + (dy + bend)
                    + " Q " + sx + " " + dy + " " + (sx + bend) + " " + dy + " H " + dx;
            }
            // Approach the underside vertically so the rubber lead disappears
            // flush at the dock face without covering any of the launcher.
            const bend = Math.min(85, (sy - 4) * 0.42);
            return "M " + sx + " " + sy + " C " + sx + " " + (sy - bend)
                + " " + dx + " " + (dy + bend) + " " + dx + " " + dy;
        }
    }

    Item {
        id: mixerPlug
        objectName: overlay.weatherLink ? "weatherStationRemovableRadioPlug" : "apolloMixerRemovableSystemPlug"
        width: overlay.movingPose?.width ?? overlay.plugHeadLength
        height: overlay.movingPose?.height ?? overlay.plugHeadWidth
        x: overlay.movingPose?.x ?? (overlay.movingMixerSeat.x - width)
        y: overlay.movingPose?.y ?? (overlay.movingMixerSeat.y - height / 2)
        visible: overlay.mixerPlugVisible
        Item {
            width: 30
            height: 47
            x: overlay.movingMixerSeat.x - mixerPlug.x - width / 2
            y: overlay.movingMixerSeat.y - mixerPlug.y
            transform: [
                Scale { origin.x: 15; origin.y: 0; xScale: overlay.plugScale; yScale: xScale },
                Rotation { origin.x: 15; origin.y: 0; angle: overlay.currentAngle }
            ]
            MediaDeckJackContactPin {
                id: mixerPlugPin
                objectName: overlay.weatherLink ? "weatherStationPulledRadioPlugContactPin" : "apolloMixerPulledSystemPlugContactPin"
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: (overlay.mixerPlugPulled || mixerGrip.parked)
                    && !mixerGrip.magnet && !overlay.fitted
            }
            MediaDeckJackBarrel {
                objectName: overlay.weatherLink ? "weatherStationRadioPlugBarrel" : "apolloMixerSystemPlugBarrel"
                grainObjectName: overlay.weatherLink ? "weatherStationRadioPlugGrain" : "apolloMixerSystemPlugGrain"
                anchors.fill: parent
            }
            MediaDeckJackAccent {
                objectName: "apolloMixerPulledSystemPlugAccent"
                anchors.fill: parent
                visible: mixerGrip.pressed || overlay.mixerPlugPulled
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
        enabled: overlay.mixerPlugVisible
        pointerSpace: overlay.contentItem
        Accessible.name: overlay.weatherLink ? "Weather Station radio plug" : "Apollo Mixer system-monitor plug"
        property bool parked: false
        property point parkedSeat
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
                motion = patch.followMotion(motion, delta);
                const freeTip = patch.tipForNeck(pointer, motion.angle, neckDepth);
                guide = patch.approach(overlay.plugKey, pointer, freeTip, patch.current(overlay.socketKey),
                    guide, "cable");
                angle = patch.guidedAngle(motion.angle, guide, pointer, freeTip);
                contact = patch.tipForNeck(pointer, angle, neckDepth);
            }
            const atHome = overlay.mixerOnSource && overlay.homeAvailable
                && (Math.hypot(contact.x - socket.x, contact.y - socket.y) <= 9
                    || Math.hypot(pointer.x - socket.x, pointer.y - socket.y) <= 9
                    || Math.hypot(next.x - socket.x, next.y - socket.y) <= 9);
            magnet = atHome ? null : patch?.nearest(overlay.plugKey, contact, contact, 14, "cable") ?? null;
            nativeSeat = next;
            handPointer = pointer;
            neckGuideActive = !!patch;
            seatTip = magnet?.point ?? (atHome ? socket : null);
            aimTarget = magnet?.angle ?? (atHome ? 90 : angle);
        }
        onPullEnded: (position, dropped) => {
            if (!dropped) { magnet = null; return; }
            const socket = overlay.mixerPoint;
            const snapsHome = overlay.mixerOnSource && overlay.homeAvailable && (Math.hypot(dragSeat.x - socket.x, dragSeat.y - socket.y) <= 9
                || Math.hypot(position.x - socket.x, position.y - socket.y) <= 9);
            const source = overlay.sourcePoint;
            // Bringing this tip to its still-attached mate shortens the run,
            // with the removable head left alongside its mate, not under it.
            const retracts = !overlay.sourcePlugLoose && !overlay.sourcePlugInHand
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
