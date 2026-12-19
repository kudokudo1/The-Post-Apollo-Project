import QtQuick
import Quickshell
import Quickshell.Wayland

// Artwork only. Both controls already refer to the desktop's current default sink.
PanelWindow {
    id: overlay
    objectName: "mediaDeckSystemMonitorLead"
    required property var deckWindow
    required property var mixerWindow
    readonly property point sourcePoint: deckWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1)
    readonly property point destinationPoint: mixerWindow?.systemMonitorJackPoint ?? Qt.point(-1, -1)
    readonly property var sourceScreen: deckWindow?.screen ?? null
    readonly property bool sameOutput: !!sourceScreen && mixerWindow?.screen === sourceScreen
    // Don't draw over a chassis when the windows overlap, or across displays.
    readonly property bool canReach: sameOutput && deckWindow?.menuOpen === true && mixerWindow?.menuOpen === true
        && sourcePoint.x >= 4 && sourcePoint.y >= 4
        && destinationPoint.x >= sourcePoint.x + 22 && destinationPoint.y >= 4
        && sourcePoint.y >= destinationPoint.y + 12
        && sourcePoint.x < sourceScreen.width && destinationPoint.x < sourceScreen.width
        && sourcePoint.y < sourceScreen.height && destinationPoint.y < sourceScreen.height
    screen: sameOutput ? sourceScreen : null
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
        x: overlay.sourcePoint.x - 4
        y: overlay.destinationPoint.y - 4
        width: Math.max(0, overlay.destinationPoint.x - x + 4)
        height: Math.max(0, overlay.sourcePoint.y - y + 3)
        startScale: overlay.deckWindow?.systemMonitorJackScale ?? 1
        endScale: 1
        run: {
            if (!overlay.canReach) return "";
            const sy = overlay.sourcePoint.y - y;
            const bend = Math.min(16, sy - 6, width - 12);
            return "M 4 " + sy + " V " + (4 + bend) + " Q 4 4 " + (4 + bend)
                + " 4 H " + (overlay.destinationPoint.x - x);
        }
    }
}