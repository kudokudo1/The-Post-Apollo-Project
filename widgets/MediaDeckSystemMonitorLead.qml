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
    property rect mixerLauncherFace: Qt.rect(0, 0, 0, 0)
    property rect alternateLauncherFace: Qt.rect(0, 0, 0, 0)

    readonly property point seatedTipPoint: deckWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1)
    // Use the split jack's actual strain-relief mouth when supported. Old
    // decks retain their short visible cord and connect at its outer tip.
    readonly property point plugMouthPoint: deckWindow?.systemMonitorLeadMouthPoint ?? Qt.point(-1, -1)
    readonly property point mixerPoint: mixerWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1)
    readonly property var sourceScreen: deckWindow?.screen ?? null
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
    // When the jack can be approached from the left, retain the actual Mixer endpoint.
    readonly property bool directRoute: sourceVisible && mixerOnSource
        && mixerPoint.x >= sourcePoint.x + 22 && mixerPoint.y >= 4
        && sourcePoint.y >= mixerPoint.y + 12
        && mixerPoint.x < sourceScreen.width && mixerPoint.y < sourceScreen.height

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
    readonly property point destinationPoint: directRoute ? mixerPoint : fallbackPoint
    readonly property bool canReach: sourceVisible && destinationPoint.x >= 0

    screen: sourceScreen
    visible: canReach
    anchors { top: true; left: true; bottom: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    MediaDeckRubberLead {
        objectName: "mediaDeckSystemMonitorCablePaint"
        x: Math.min(overlay.sourcePoint.x, overlay.destinationPoint.x) - 4
        y: overlay.destinationPoint.y - 4
        width: Math.max(0, Math.max(overlay.sourcePoint.x, overlay.destinationPoint.x) - x + 4)
        height: Math.max(0, overlay.sourcePoint.y - y + 3)
        startScale: overlay.deckWindow?.systemMonitorJackScale ?? 1
        endScale: 1
        run: {
            if (!overlay.canReach) return "";
            const sx = overlay.sourcePoint.x - x;
            const sy = overlay.sourcePoint.y - y;
            const dx = overlay.destinationPoint.x - x;
            if (overlay.directRoute) {
                const bend = Math.min(16, sy - 6, width - 12);
                return "M " + sx + " " + sy + " V " + (4 + bend)
                    + " Q " + sx + " 4 " + (sx + bend) + " 4 H " + dx;
            }
            // Approach the underside vertically so the rubber lead disappears
            // flush at the dock face without covering any of the launcher.
            const bend = Math.min(85, (sy - 4) * 0.42);
            return "M " + sx + " " + sy + " C " + sx + " " + (sy - bend)
                + " " + dx + " " + (4 + bend) + " " + dx + " 4";
        }
    }
}
