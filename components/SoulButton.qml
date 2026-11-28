import QtQuick
import Qt5Compat.GraphicalEffects

// Joy / Soul: contextual creator information. The owner retains popup state
// and click handlers. Use the ordinary ActionButton input and glow lifecycle.
ActionButton {
    id: root
    implicitWidth: 28
    implicitHeight: 28
    width: implicitWidth
    height: width
    label: "i"
    showLabel: false
    contentPadding: Math.max(2, Math.round(Math.min(width, height) / 7))
    readonly property real artworkExtent: Math.max(0, Math.min(width, height) - contentPadding)
    readonly property bool artworkGlowActive: soulArtwork.layer.enabled
    accentColor: Colors.yellow
    idleForegroundColor: Colors.white
    hoverForegroundColor: Colors.orange
    selectedForegroundColor: Colors.magenta
    idleContentGlowColor: Colors.magenta
    hoverContentGlowColor: Colors.magenta
    pressedContentGlowColor: Colors.magenta
    selectedContentGlowColor: Colors.magenta
    keyboardSelectedContentGlowColor: Colors.magenta
    idleSoftGlowColor: Colors.magenta
    hoverSoftGlowColor: Colors.magenta
    pressedSoftGlowColor: Colors.magenta
    selectedSoftGlowColor: Colors.magenta
    keyboardSelectedSoftGlowColor: Colors.magenta
    // Source-local composition: no detached sampler or duplicate silhouette.
    contentGlowEnabled: false
    contentGlowSource: null
    contentGlowRadius: Math.max(3, Math.min(8, Math.round(artworkExtent * 0.22)))
    contentGlowSamples: 7
    contentGlowIdleOpacity: 0.70
    contentGlowHoverOpacity: 0.85
    contentGlowPressedOpacity: 1.0
    contentGlowSelectedOpacity: 1.0
    contentGlowKeyboardSelectedOpacity: 0.85
    // Keep the normal ActionButton wash-safe perimeter and state fills.
    // The existing active ink variant preserves contrast on filled faces.
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    Accessible.name: "Information"

    Image {
        id: soulArtwork
        objectName: "soulArtwork"
        anchors.centerIn: parent
        width: root.artworkExtent
        height: root.artworkExtent
        source: Qt.resolvedUrl(root.pressed || root.selected || root.cursorPrimaryNotActivated
                               || (root.hovered && !root.pointerSecondaryHovered)
                               ? "../assets/prism/soul-joy-compact-active.svg"
                               : "../assets/prism/soul-joy-compact.svg")
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        // Stable bounded SVG raster; size changes move and scale the same ink.
        asynchronous: false
        cache: true
        sourceSize: Qt.size(192, 192)

        // Qt injects the layer texture. Never sample the source item directly.
        layer.enabled: root.visible && width > 0 && height > 0
                       && status === Image.Ready
                       && root.effectiveContentGlowOpacity > 0
        layer.samplerName: "source"
        layer.effect: DropShadow {
            horizontalOffset: 0
            verticalOffset: 0
            radius: root.contentGlowRadius
            samples: root.contentGlowSamples
            spread: 0.22
            transparentBorder: true
            cached: false
            color: root.withOpacity(root.contentGlowColor,
                                    root.effectiveContentGlowOpacity)
        }
    }
}
