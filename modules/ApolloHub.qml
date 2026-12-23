import QtQuick
import Quickshell
import "../components"

// ApolloHubW's center dock inherits Calendar's three-part ornament;
// clicking it opens the Hub once the shell mounts the paired window.
DockButton {
    id: dock
    // Semantic border // white border, matching chassis glow
    borderEnabled: true
    normalBorderColor: Colors.white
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

    // Hologram H6 pilot: one finite ornament glint on a meaningful entry.
    // No idle animation, timer or new glow plane. Keep the shared DockButton
    // state colors and single shaped mark; the star alone catches the light.
    property bool ornamentGlintEnabled: true
    property real ornamentGlint: 0
    readonly property bool ornamentGlintRunning: glintAnimation.running
    readonly property color ornamentInk: open
        ? Qt.lighter(foregroundColor, 1 + 0.23 * ornamentGlint)
        : Qt.tint(foregroundColor, Qt.rgba(Colors.cyan.r, Colors.cyan.g,
            Colors.cyan.b, 0.72 * ornamentGlint))

    function stopOrnamentGlint() {
        glintAnimation.stop();
        ornamentGlint = 0;
    }
    function startOrnamentGlint() {
        if (!ornamentGlintEnabled || !visible || !interactive) return;
        stopOrnamentGlint();
        glintAnimation.start();
    }
    SequentialAnimation {
        id: glintAnimation
        running: false
        loops: 1
        NumberAnimation { target: dock; property: "ornamentGlint"; from: 0; to: 1; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: dock; property: "ornamentGlint"; from: 1; to: 0; duration: 300; easing.type: Easing.InOutQuad }
    }
    onHoverEntered: if (!open) startOrnamentGlint()
    onHoverExited: if (!open) stopOrnamentGlint()
    onMenuOpenChanged: {
        if (menuOpen) startOrnamentGlint();
        else stopOrnamentGlint();
    }
    onVisibleChanged: if (!visible) stopOrnamentGlint()
    onInteractiveChanged: if (!interactive) stopOrnamentGlint()
    onOrnamentGlintEnabledChanged: if (!ornamentGlintEnabled) stopOrnamentGlint()

    // Keep the Unicode ornaments and emoji in ONE run to retain the original
    // Calendar text shaping and avoid doubled, separately sampled glow planes.
    NotoText {
        id: hubMark
        objectName: "apolloHubMark"
        anchors.centerIn: parent
        textFormat: Text.StyledText
        text: " ⌯⌲ <font color='" + (dock.open ? Colors.magenta : Colors.orange) + "'>🗓</font> <font color='" + dock.ornamentInk + "'>⋆˙⟡</font> "
        font.pixelSize: 20
        color: dock.foregroundColor
    }

    onLeftClicked: toggleRequested()
}
