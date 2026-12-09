import QtQuick
import Quickshell
import "../components"

// ApolloHubW's center dock inherits Calendar's three-part ornament;
// clicking it opens the Hub once the shell mounts the paired window.
DockButton {
    id: dock
    // Semantic border // TEST: white border, orange glow
    borderEnabled: true
    normalBorderColor: Colors.white
    normalBorderGlowColor: Colors.orange
    borderGlowEnabled: true
    // SwayPX-inspired pilot: brighter halo without widening the border.
    borderWidth: 1
    softGlowBlur: 20
    softGlowSpread: 0
    softGlowIdleOpacity: 1.0
    softGlowHoverOpacity: 1.0
    softGlowPressedOpacity: 1.0
    softGlowOpenOpacity: 1.0

    property bool menuOpen: false
    signal toggleRequested()

    implicitWidth: 113
    implicitHeight: 50
    radius: 7
    open: menuOpen

    // White ornaments and orange Calendar turn magenta together when open.
    // Keep the chassis and sampled artwork glow magenta in every state.
    normalForegroundColor: Colors.white
    hoverForegroundColor: Colors.white
    pressedForegroundColor: Colors.white
    openForegroundColor: Colors.magenta

    normalDockGlowColor: Colors.magenta
    hoverDockGlowColor: Colors.magenta
    pressedDockGlowColor: Colors.magenta
    openGlowColor: Colors.magenta

    normalContentGlowColor: Colors.magenta
    hoverContentGlowColor: Colors.magenta
    pressedContentGlowColor: Colors.magenta
    contentGlowSource: hubMark
    trackArtworkGlowLocally: true

    // Keep the Unicode ornaments and emoji in ONE run to retain the original
    // Calendar text shaping and avoid doubled, separately sampled glow planes.
    NotoText {
        id: hubMark
        anchors.centerIn: parent
        textFormat: Text.StyledText
        text: " ⌯⌲ <font color='" + (dock.open ? Colors.magenta : Colors.orange) + "'>🗓</font> ⋆˙⟡ "
        font.pixelSize: 20
        color: dock.foregroundColor
    }

    onLeftClicked: toggleRequested()
}
