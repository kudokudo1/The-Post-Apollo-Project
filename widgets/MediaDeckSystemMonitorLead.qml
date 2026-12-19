import QtQuick
import Quickshell
import Quickshell.Wayland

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
    function pointOnSource(point) {
        return !!sourceScreen && point.x >= 4 && point.y >= 4
            && point.x < sourceScreen.width && point.y < sourceScreen.height;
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
    readonly property point dockedMixerMouth: Qt.point(mixerPoint.x - (hasMixerPlug ? plugHeadLength - plugScale : 0), mixerPoint.y)
    // When the jack can be approached from the left, retain the actual Mixer endpoint.
    readonly property bool directRoute: sourceVisible && mixerOnSource
        && (weatherLink ? (mixerPlugPulled || deckWindow?.weatherRadioPlugInHand === true
                || dockedMixerMouth.x >= sourcePoint.x + 12)
            : dockedMixerMouth.x >= sourcePoint.x + (hasMixerPlug ? 12 : 22)) && mixerPoint.y >= 4
        && (weatherLink || sourcePoint.y >= mixerPoint.y + 12)
        && mixerPoint.x < sourceScreen.width && mixerPoint.y < sourceScreen.height
    readonly property bool mixerPlugVisible: directRoute && hasMixerPlug
    readonly property bool mixerPlugPulled: mixerGrip.pulled
    readonly property point parkedMixerOffset: mixerGrip.parked
        ? Qt.point(-Math.min(15, Math.max(0, dockedMixerMouth.x - 2)), 0)
        : Qt.point(0, 0)
    readonly property point visibleMixerOffset: mixerPlugPulled ? mixerGrip.offset : parkedMixerOffset
    readonly property point movingMixerSeat: Qt.point(mixerPoint.x + visibleMixerOffset.x, mixerPoint.y + visibleMixerOffset.y)
    readonly property point movingMixerMouth: Qt.point(dockedMixerMouth.x + visibleMixerOffset.x, dockedMixerMouth.y + visibleMixerOffset.y)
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
        // The cable and its soft bends remain entirely click-through. Only
        // the open Mixer plug's original plastic silhouette is interactive.
        x: Math.floor(mixerGrip.x + 15 * overlay.plugScale)
        y: Math.floor(mixerGrip.y + 3 * overlay.plugScale)
        width: overlay.mixerPlugVisible ? Math.ceil(26 * overlay.plugScale) : 0
        height: overlay.mixerPlugVisible ? Math.ceil(24 * overlay.plugScale) : 0
        Region {
            x: Math.floor(mixerGrip.x + overlay.plugScale)
            y: Math.floor(mixerGrip.y + 10 * overlay.plugScale)
            width: overlay.mixerPlugVisible ? Math.ceil(14 * overlay.plugScale) : 0
            height: overlay.mixerPlugVisible ? Math.ceil(10 * overlay.plugScale) : 0
            intersection: Intersection.Combine
        }
    }

    MediaDeckRubberLead {
        objectName: overlay.weatherLink ? "mediaDeckWeatherRadioCablePaint" : "mediaDeckSystemMonitorCablePaint"
        readonly property real pullMargin: overlay.mixerPlugPulled || overlay.weatherLink ? 68 : 0
        startScale: (overlay.weatherLink ? overlay.deckWindow?.weatherRadioJackScale : overlay.deckWindow?.systemMonitorJackScale) ?? 1
        endScale: overlay.plugScale
        // Join beneath a few units of opaque strain relief, not at the last
        // antialiased pixel of the SVG. This leaves the sockets, bends and
        // launcher fallbacks alone, and stays joined with either plug in hand.
        readonly property point sourceJoin: overlay.useMouth
            ? Qt.point(overlay.sourcePoint.x, overlay.sourcePoint.y + 4 * startScale) : overlay.sourcePoint
        readonly property point destinationJoin: overlay.directRoute && overlay.hasMixerPlug
            ? Qt.point(overlay.destinationPoint.x + 4 * endScale, overlay.destinationPoint.y) : overlay.destinationPoint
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
            if (overlay.weatherLink && overlay.directRoute) {
                const lift = Math.max(18, Math.min(60, sy - 6, Math.hypot(dx - sx, dy - sy) * .35));
                const approach = Math.max(18, Math.min(60, Math.abs(dx - sx) * .45));
                return "M " + sx + " " + sy + " C " + sx + " " + (sy - lift)
                    + " " + (dx - approach) + " " + dy + " " + dx + " " + dy;
            }
            if (overlay.mixerPlugPulled || mixerGrip.parked) {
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
        width: overlay.plugHeadLength
        height: overlay.plugHeadWidth
        x: overlay.movingMixerSeat.x - width
        y: overlay.movingMixerSeat.y - height / 2
        visible: overlay.mixerPlugVisible
        Item {
            width: 30
            height: 47
            anchors.centerIn: parent
            scale: overlay.plugScale
            rotation: 90
            MediaDeckJackContactPin {
                id: mixerPlugPin
                objectName: overlay.weatherLink ? "weatherStationPulledRadioPlugContactPin" : "apolloMixerPulledSystemPlugContactPin"
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                visible: overlay.mixerPlugPulled || mixerGrip.parked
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
        x: overlay.mixerPoint.x - width + overlay.parkedMixerOffset.x
        y: overlay.mixerPoint.y - height / 2 + overlay.parkedMixerOffset.y
        width: overlay.plugHeadLength
        height: overlay.plugHeadWidth
        enabled: overlay.mixerPlugVisible
        pointerSpace: overlay.contentItem
        Accessible.name: overlay.weatherLink ? "Weather Station radio plug" : "Apollo Mixer system-monitor plug"
        property bool parked: false
        property point offset: Qt.point(0, 0)
        onPullMoved: delta => {
            const screen = overlay.sourceScreen;
            if (!screen) return;
            const anchor = overlay.mixerPoint;
            const tipClearance = Math.max(0, -mixerPlugPin.y) * overlay.plugScale;
            offset = Qt.point(Math.min(screen.width - tipClearance - 1,
                Math.max(width + 1, anchor.x + overlay.parkedMixerOffset.x + delta.x)) - anchor.x,
                Math.min(screen.height - height / 2 - 1, Math.max(height / 2 + 1, anchor.y + overlay.parkedMixerOffset.y + delta.y)) - anchor.y);
        }
        onPullEnded: (position, dropped) => {
            if (dropped) {
                const socket = overlay.mixerPoint;
                parked = Math.hypot(offset.x, offset.y) > 7
                    && Math.hypot(position.x - socket.x, position.y - socket.y) > 7;
            }
            offset = Qt.point(0, 0);
        }
    }
}
