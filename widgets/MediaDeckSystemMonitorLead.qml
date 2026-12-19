import QtQuick
import Quickshell
import Quickshell.Wayland

// Artwork only. Both controls already refer to the desktop's current default sink.
PanelWindow {
    id: overlay
    objectName: "mediaDeckSystemMonitorLead"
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
        deckWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1), deckTopReservation)
    readonly property point plugMouthPoint: fromLayerSpace(
        deckWindow?.systemMonitorLeadMouthPoint ?? Qt.point(-1, -1), deckTopReservation)
    readonly property point mixerPoint: fromLayerSpace(
        mixerWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1), modernDeck ? topReservationFor(mixerWindow) : 0)
    function pointOnSource(point) {
        return !!sourceScreen && point.x >= 4 && point.y >= 4
            && point.x < sourceScreen.width && point.y < sourceScreen.height;
    }
    readonly property bool useMouth: pointOnSource(plugMouthPoint)
    readonly property point sourcePoint: useMouth ? plugMouthPoint : seatedTipPoint
    readonly property bool sourceVisible: deckWindow?.menuOpen === true && pointOnSource(sourcePoint)
    // Do not retire the local stub until the seamless replacement is mapped.
    readonly property bool paintsFromMouth: useMouth && canReach && backingWindowVisible
    readonly property bool mixerOnSource: !!sourceScreen && mixerWindow?.screen === sourceScreen
        && mixerWindow?.menuOpen === true
    readonly property int plugHeadLength: 47
    readonly property int plugHeadWidth: 30
    readonly property bool hasMixerPlug: mixerWindow?.systemMonitorRemovablePlug === true
    readonly property point dockedMixerMouth: Qt.point(mixerPoint.x - (hasMixerPlug ? plugHeadLength - 1 : 0), mixerPoint.y)
    // When the jack can be approached from the left, retain the actual Mixer endpoint.
    readonly property bool directRoute: sourceVisible && mixerOnSource
        && dockedMixerMouth.x >= sourcePoint.x + (hasMixerPlug ? 12 : 22) && mixerPoint.y >= 4
        && sourcePoint.y >= mixerPoint.y + 12
        && mixerPoint.x < sourceScreen.width && mixerPoint.y < sourceScreen.height
    readonly property bool mixerPlugVisible: directRoute && hasMixerPlug
    readonly property bool mixerPlugPulled: mixerGrip.pulled
    readonly property point movingMixerSeat: Qt.point(mixerPoint.x + mixerGrip.offset.x, mixerPoint.y + mixerGrip.offset.y)
    readonly property point movingMixerMouth: Qt.point(dockedMixerMouth.x + mixerGrip.offset.x, dockedMixerMouth.y + mixerGrip.offset.y)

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
        // The cable and its soft bends remain entirely click-through. Only
        // the open Mixer plug's original plastic silhouette is interactive.
        x: Math.floor(mixerGrip.x + 15)
        y: Math.floor(mixerGrip.y + 3)
        width: overlay.mixerPlugVisible ? 26 : 0
        height: overlay.mixerPlugVisible ? 24 : 0
        Region {
            x: Math.floor(mixerGrip.x + 1)
            y: Math.floor(mixerGrip.y + 10)
            width: overlay.mixerPlugVisible ? 14 : 0
            height: overlay.mixerPlugVisible ? 10 : 0
            intersection: Intersection.Combine
        }
    }

    MediaDeckRubberLead {
        objectName: "mediaDeckSystemMonitorCablePaint"
        readonly property real pullMargin: overlay.mixerPlugPulled ? 68 : 0
        x: Math.min(overlay.sourcePoint.x, overlay.destinationPoint.x) - 4 - pullMargin
        y: Math.min(overlay.sourcePoint.y, overlay.destinationPoint.y) - 4 - pullMargin
        width: Math.max(0, Math.max(overlay.sourcePoint.x, overlay.destinationPoint.x) - x + 4)
        height: Math.max(0, Math.max(overlay.sourcePoint.y, overlay.destinationPoint.y) - y + 3)
        startScale: overlay.deckWindow?.systemMonitorJackScale ?? 1
        endScale: 1
        run: {
            if (!overlay.canReach) return "";
            const sx = overlay.sourcePoint.x - x;
            const sy = overlay.sourcePoint.y - y;
            const dx = overlay.destinationPoint.x - x;
            const dy = overlay.destinationPoint.y - y;
            if (overlay.mixerPlugPulled) {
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
                + " " + dx + " " + (4 + bend) + " " + dx + " 4";
        }
    }

    Item {
        id: mixerPlug
        objectName: "apolloMixerRemovableSystemPlug"
        width: overlay.plugHeadLength
        height: overlay.plugHeadWidth
        x: overlay.movingMixerSeat.x - width
        y: overlay.movingMixerSeat.y - height / 2
        visible: overlay.mixerPlugVisible
        Item {
            width: overlay.plugHeadWidth
            height: overlay.plugHeadLength
            anchors.centerIn: parent
            rotation: 90
            MediaDeckJackContactPin {
                id: mixerPlugPin
                objectName: "apolloMixerPulledSystemPlugContactPin"
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: overlay.mixerPlugPulled
            }
            MediaDeckJackBarrel {
                objectName: "apolloMixerSystemPlugBarrel"
                grainObjectName: "apolloMixerSystemPlugGrain"
                anchors.fill: parent
            }
        }
    }

    MouseArea {
        id: mixerGrip
        objectName: "apolloMixerSystemPlugDrag"
        x: overlay.mixerPoint.x - width
        y: overlay.mixerPoint.y - height / 2
        width: overlay.plugHeadLength
        height: overlay.plugHeadWidth
        enabled: overlay.mixerPlugVisible
        hoverEnabled: enabled
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        cursorShape: pulled ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        Accessible.name: "Apollo Mixer system-monitor plug"
        property point pressPoint: Qt.point(0, 0)
        property point offset: Qt.point(0, 0)
        property bool pulled: false
        function movePlug(dx, dy) {
            if (!pulled && dx * dx + dy * dy < 25) return;
            const screen = overlay.sourceScreen;
            if (!screen) return;
            const anchor = overlay.mixerPoint;
            const tipClearance = Math.max(0, -mixerPlugPin.y);
            offset = Qt.point(Math.min(screen.width - tipClearance - 1,
                Math.max(width + 1, anchor.x + dx)) - anchor.x,
                Math.min(screen.height - height / 2 - 1, Math.max(height / 2 + 1, anchor.y + dy)) - anchor.y);
            pulled = true;
        }
        function reseat() {
            pulled = false;
            offset = Qt.point(0, 0);
        }
        onPressed: mouse => { pressPoint = Qt.point(mouse.x, mouse.y); }
        onPositionChanged: mouse => {
            if (pressed) movePlug(mouse.x - pressPoint.x, mouse.y - pressPoint.y);
        }
        onReleased: reseat()
        onCanceled: reseat()
        onEnabledChanged: if (!enabled) reseat()
    }
}
