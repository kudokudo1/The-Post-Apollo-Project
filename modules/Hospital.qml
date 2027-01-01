import QtQuick
import Quickshell
import "../components"

DockButton {
    id: dock
    // Semantic border // default: existing identity
    borderEnabled: true
    normalBorderColor: Colors.white

    implicitHeight: 50
    implicitWidth: Math.max(72, hospitalMark.implicitWidth + 18)

    // Keep these exposed so the mark can be tuned without rebuilding the button.
    property int beatPixelSize: 11
    property int centerPixelSize: 28
    property int markSpacing: 0

    property bool menuOpen: false
    signal toggleRequested()

    open: menuOpen

    normalForegroundColor: Colors.white
    hoverForegroundColor: Colors.magenta
    pressedForegroundColor: Colors.magenta

    normalContentGlowColor: Colors.magenta
    hoverContentGlowColor: Colors.magenta
    pressedContentGlowColor: Colors.magenta

    normalDockGlowColor: Colors.magenta
    hoverDockGlowColor: Colors.magenta
    pressedDockGlowColor: Colors.magenta

    contentGlowSource: hospitalMark

    Row {
        id: hospitalMark

        anchors.centerIn: parent
        spacing: dock.markSpacing
        height: 34

        GohuGlyphText {
            height: hospitalMark.height
            text: "ﮩ٨ـﮩﮩ"
            font.pixelSize: dock.beatPixelSize
            verticalAlignment: Text.AlignVCenter
            // Heartbeat glyphs follow the same foreground/open state as ⚚.
            color: dock.foregroundColor
        }

        NotoText {
            height: hospitalMark.height
            text: "⚚"
            font.pixelSize: dock.centerPixelSize
            verticalAlignment: Text.AlignVCenter
            color: dock.foregroundColor
        }

        GohuGlyphText {
            height: hospitalMark.height
            text: "ﮩ٨ـﮩ"
            font.pixelSize: dock.beatPixelSize
            verticalAlignment: Text.AlignVCenter
            // Heartbeat glyphs follow the same foreground/open state as ⚚.
            color: dock.foregroundColor
        }
    }

    onLeftClicked: {
        dock.toggleRequested();
    }
}
