import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services.notifications

DockButton {
    id: dock
    // Semantic border // default: existing identity
    borderEnabled: true
    normalBorderColor: Colors.white

    signal toggleRequested

    property bool menuOpen: false

    implicitHeight: 50
    implicitWidth: 130

    open: menuOpen

    normalForegroundColor: Colors.white
    hoverForegroundColor: Colors.white
    pressedForegroundColor: Colors.white

    normalContentGlowColor: Colors.cyan
    hoverContentGlowColor: Colors.orange
    pressedContentGlowColor: Colors.magenta

    normalDockGlowColor: Colors.cyan
    hoverDockGlowColor: Colors.orange
    pressedDockGlowColor: Colors.magenta

    contentGlowSource: text

    // One original line keeps the decorated mark visually centered.
    GohuText {
        id: text
        anchors.centerIn: parent
        textFormat: Text.StyledText
        text: "-⋆<font color='" + dock.foregroundColor + "'>🗒</font>⋆-"
        font.pixelSize: 25
        // Open-state punctuation follows the module foreground and glow.
        color: dock.foregroundColor
    }

    onLeftClicked: {
        dock.toggleRequested();
    }
}
