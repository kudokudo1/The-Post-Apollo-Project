import QtQuick
import Quickshell
import "../components"

DockButton {
    id: bluetoothDock
    // Semantic border // default: existing identity
    borderEnabled: true
    normalBorderColor: Colors.white

    implicitHeight: 50
    implicitWidth: 85

    normalForegroundColor: Colors.white
    hoverForegroundColor: Colors.white
    pressedForegroundColor: Colors.white

    normalContentGlowColor: Colors.cyan
    hoverContentGlowColor: Colors.orange
    pressedContentGlowColor: Colors.magenta

    normalDockGlowColor: Colors.cyan
    hoverDockGlowColor: Colors.orange
    pressedDockGlowColor: Colors.magenta

    // The resting glyph expresses Bluetooth's color identity, not live
    // traffic or pairing. Keep the original state-dependent halo/engraving.
    readonly property color glyphCoreColor: energized ? foregroundColor : Colors.blue
    contentGlowSource: bluetoothText

    // Styled text preserves the exact original centered line geometry.
    Text {
        id: bluetoothText
        anchors.centerIn: parent
        // The glyph's optical center sits below its font box center.
        // Lift only this original text item; DockButton's sampled glow follows.
        anchors.verticalCenterOffset: -2
        textFormat: Text.StyledText
        text: "(<font color='" + bluetoothDock.glyphCoreColor + "'>˓✟˒</font>)"
        font.pixelSize: 20
        // The parentheses inherit normal/hover/pressed/open foreground state.
        color: bluetoothDock.foregroundColor
    }
}
