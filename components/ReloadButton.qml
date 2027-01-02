import QtQuick
import QtQuick.Controls as Controls

// Reusable reload/refresh glyph control. Its owner decides what "reload"
// actually does: this component never changes time, restarts a service, or
// triggers a host operation by itself.
//
// Use the shared wash-safe outline and source-aligned glyph glow; keep
// the action's SEMANTIC hue in the glyph, border, and every glow state.
// For TimeW, yellow stays the reload identity while the hover/selected
// surface becomes orange, intentionally distinct from the Close ×.
ActionButton {
    id: reloadButton
    documentSelectionRole:"exclude"

    property color semanticColor: Colors.yellow
    property color hoverSurfaceColor: Colors.orange
    // Ordinary reload/refresh is an actual rerun. Static C10 is the default;
    // a separate legacy symbol remains for specialized navigation/restart.
    // Only an owner with explicit evidence may opt into a loading snake.
    property bool rerunArtworkEnabled: true
    property bool loadingArtworkEnabled: !!repeatLifecycle
    property string loadingPhase: repeatLifecycle?.phase ?? "idle"
    property real loadingProgress: repeatLifecycle?.progress ?? -1
    showLabel: !loadingArtworkEnabled && !rerunArtworkEnabled && label.length>0
    contentGlowSource: loadingArtworkEnabled ? contentItem
        : rerunArtworkEnabled ? staticSnake.item : labelItem
    trackCustomGlowLocally: rerunArtworkEnabled && !loadingArtworkEnabled

    // Preserve the existing header footprint and specialized legacy glyph.
    implicitWidth: 35
    implicitHeight: 32
    width: implicitWidth
    height: implicitHeight

    label: "⟳"
    labelPixelSize: 22
    contentPadding: 3
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Reload"

    destructive: false
    accentColor: semanticColor

    idleFillColor: Colors.black
    hoverFillColor: hoverSurfaceColor
    pressedFillColor: accentColor
    selectedFillColor: hoverSurfaceColor
    keyboardSelectedFillColor: hoverSurfaceColor

    idleForegroundColor: accentColor
    hoverForegroundColor: accentColor
    pressedForegroundColor: Colors.black
    selectedForegroundColor: accentColor
    keyboardSelectedForegroundColor: accentColor

    idleBorderColor: accentColor
    hoverBorderColor: accentColor
    pressedBorderColor: Colors.black
    selectedBorderColor: accentColor
    keyboardSelectedBorderColor: accentColor
    idleBorderWidth: 1
    hoverBorderWidth: 1
    pressedBorderWidth: 1
    selectedBorderWidth: 1
    keyboardSelectedBorderWidth: 1

    radius: 0
    clip: false

    // Use the actual rendered artwork as the shadow source.
    // No second glyph, unguarded shadow, or independent pointer handler.
    trackLabelGlowLocally: true
    contentGlowEnabled: true
    idleContentGlowColor: accentColor
    hoverContentGlowColor: accentColor
    pressedContentGlowColor: accentColor
    selectedContentGlowColor: accentColor
    keyboardSelectedContentGlowColor: accentColor
    contentGlowRadius: 7
    contentGlowSamples: 7
    contentGlowIdleOpacity: 0.34
    contentGlowHoverOpacity: 0.72
    contentGlowPressedOpacity: 1.0
    contentGlowSelectedOpacity: 0.72
    contentGlowKeyboardSelectedOpacity: 0.72

    // A rectangular shadow can paint over its parent face in Qt RHI.
    // Keep the rim illuminated, with the ordinary opaque face above it.
    washSafePerimeter: true
    softGlowEnabled: true
    softGlowSpread: 3
    softGlowMargin: 0
    idleSoftGlowColor: accentColor
    hoverSoftGlowColor: accentColor
    pressedSoftGlowColor: accentColor
    selectedSoftGlowColor: accentColor
    keyboardSelectedSoftGlowColor: accentColor
    softGlowIdleOpacity: 0.48
    softGlowHoverOpacity: 0.70
    softGlowPressedOpacity: 1.0
    softGlowSelectedOpacity: 0.70
    softGlowKeyboardSelectedOpacity: 0.70

    wideGlowEnabled: false
    wideGlowSpread: 10
    idleWideGlowColor: accentColor
    hoverWideGlowColor: accentColor
    pressedWideGlowColor: accentColor
    selectedWideGlowColor: accentColor
    keyboardSelectedWideGlowColor: accentColor
    wideGlowIdleOpacity: 0.22
    wideGlowHoverOpacity: 0.32
    wideGlowPressedOpacity: 1.0
    wideGlowSelectedOpacity: 0.32
    wideGlowKeyboardSelectedOpacity: 0.32

    Loader {
        id: staticSnake
        objectName: "managedReloadStaticArtwork"
        anchors.centerIn: parent
        width: Math.max(0,Math.min(parent.width-4,parent.height-4,24))
        height: width
        active: reloadButton.rerunArtworkEnabled && !reloadButton.loadingArtworkEnabled
        sourceComponent: ResetOuroborosArtwork {
            objectName: "resetOuroborosArtwork"
            activationTarget: reloadButton
            activationMode: "action"
            ink: reloadButton.foregroundColor
        }
    }
    Loader {
        anchors.centerIn: parent
        width: Math.max(0,Math.min(parent.width-4,parent.height-4,24))
        height: width
        active: reloadButton.loadingArtworkEnabled
        sourceComponent: LoadingOuroboros {
            objectName: "managedReloadLoadingArtwork"
            phase: reloadButton.loadingPhase
            progress: reloadButton.loadingProgress
            reducedMotion: !!reloadButton.repeatLifecycle?.reducedMotion
            ink: reloadButton.foregroundColor
            failureInk: reloadButton.hovered || reloadButton.pressed || reloadButton.effectiveSelected
                ? reloadButton.foregroundColor : Colors.red
        }
    }
    Controls.ToolTip.visible:(loadingArtworkEnabled||rerunArtworkEnabled)&&hovered&&visible&&available
    Controls.ToolTip.text:reloadButton.Accessible.name
    Controls.ToolTip.delay:500
    signal reloadRequested()
    onLeftClicked: reloadButton.reloadRequested()
}
