import QtQuick
import Qt5Compat.GraphicalEffects

// Kudo//Kudo2 (kudokudo1) / Soul: contextual creator information.
// One shared preview/pin state; consumers bind their existing popup visibility.
ActionButton {
    id: root
    documentSelectionRole:"exclude"
    implicitWidth: 28
    implicitHeight: 28
    width: implicitWidth
    height: width
    readonly property string soulName: "Kudo//Kudo2"
    readonly property string creatorHandle: "kudokudo1"
    // Context changes invalidate a pin even if the same button is reused.
    property string contextId: ""
    property bool informationEnabled: true
    readonly property bool pinned: pinState.held
    readonly property bool informationOpen:
        informationEnabled && visible && available && interactive
        && (hovered || pinned)
    selected: informationOpen

    QtObject {
        id: pinState
        property bool held: false
    }
    function dismissInformation() { pinState.held = false }
    function pinInformation() { pinState.held = true }
    signal beforeInformationToggle()
    onContextIdChanged: dismissInformation()
    onVisibleChanged: if (!visible) dismissInformation()
    onAvailableChanged: if (!available) dismissInformation()
    onInteractiveChanged: if (!interactive) dismissInformation()
    onInformationEnabledChanged: if (!informationEnabled) dismissInformation()

    // A connection preserves callers' existing onLeftClicked handlers.
    Connections {
        target: root
        function onLeftClicked(mouseEvent) {
            if (!root.visible || !root.available || !root.interactive) return;
            root.beforeInformationToggle();
            if (root.informationEnabled)
                pinState.held = !pinState.held
        }
    }

    label: "i"
    showLabel: false
    contentPadding: Math.max(2, Math.round(Math.min(width, height) / 7))
    // Opt-in for mechanically traveling keys whose hover should stay bright.
    property bool yellowHoverBlackPress: false
    property bool referenceArtworkVisible: true
    readonly property real artworkExtent: Math.max(0, Math.min(artworkFaceWidth, artworkFaceHeight) - contentPadding)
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
    // Inherit the ActionButton family's calibrated opacity, radius and samples.
    // Keep the normal ActionButton wash-safe perimeter and state fills.
    // The existing active ink variant preserves contrast on filled faces.
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"
    Accessible.name: soulName + " // Information"

    Image {
        id: soulArtwork
        objectName: "soulArtwork"
        visible:root.referenceArtworkVisible
        anchors.centerIn: parent
        width: root.artworkExtent
        height: root.artworkExtent
        source: root.yellowHoverBlackPress
            ? Qt.resolvedUrl(root.pressed && root.moldedFaceInset
                ? "../assets/prism/soul-kudo-compact-active.svg"
                : root.hovered && !root.pointerSecondaryHovered
                    ? "../assets/prism/soul-kudo-compact-hover-yellow.svg"
                    : "../assets/prism/soul-kudo-compact.svg")
            : Qt.resolvedUrl(root.pressed || root.selected || root.cursorPrimaryNotActivated
                || (root.hovered && !root.pointerSecondaryHovered)
                ? "../assets/prism/soul-kudo-compact-active.svg"
                : "../assets/prism/soul-kudo-compact.svg")
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        // Stable bounded SVG raster; size changes move and scale the same ink.
        asynchronous: false
        cache: true
        sourceSize: Qt.size(192, 192)

        // Qt injects the layer texture. Never sample the source item directly.
        layer.enabled: root.visible && root.referenceArtworkVisible && width > 0 && height > 0
                       && status === Image.Ready
                       && root.effectiveContentGlowOpacity > 0
        layer.samplerName: "source"
        layer.effect: DropShadow {
            horizontalOffset: 0
            verticalOffset: 0
            radius: root.contentGlowRadius
            samples: root.contentGlowSamples
            transparentBorder: true
            cached: false
            color: root.withOpacity(root.contentGlowColor,
                                    root.effectiveContentGlowOpacity)
        }
    }
}
