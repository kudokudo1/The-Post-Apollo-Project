import QtQuick

// Recoverable Trash action, never a permanent Burn and never a dock launcher.
// One canonical glyph and sampled HASH: the dark resting cap is independent
// of the green/red identity. Interaction signals belong to the actual owner.
ActionButton {
    id: control
    label: "Trash"
    showLabel: false
    accentColor: Colors.green
    redActionFace: true
    redDismissPress: true
    idleForegroundColor: Colors.green
    hoverForegroundColor: Colors.red
    selectedForegroundColor: Colors.red
    keyboardSelectedForegroundColor: Colors.red
    idleBorderColor: Colors.green
    hoverBorderColor: Colors.red
    selectedBorderColor: Colors.red
    keyboardSelectedBorderColor: Colors.red
    idleContentGlowColor: Colors.green
    hoverContentGlowColor: Colors.red
    pressedContentGlowColor: Colors.red
    selectedContentGlowColor: Colors.red
    keyboardSelectedContentGlowColor: Colors.red
    idleSoftGlowColor: Colors.green
    hoverSoftGlowColor: Colors.red
    pressedSoftGlowColor: Colors.red
    selectedSoftGlowColor: Colors.red
    keyboardSelectedSoftGlowColor: Colors.red
    contentGlowRadius: VisualLanguage.textHashRadius
    contentGlowSamples: VisualLanguage.textHashSamples
    contentGlowIdleOpacity: VisualLanguage.textHashOpacity
    contentGlowHoverOpacity: VisualLanguage.textHashOpacity
    washSafePerimeter: true
    perimeterGlowEnabled: true
    wideGlowEnabled: false
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Move to recoverable Trash"

    contentGlowEnabled: false
    contentGlowSource: null
    property alias artworkObjectName: glyph.objectName
    readonly property alias hashGlow: hash
    ArtworkHashGlow {
        id: hash
        objectName: "trashActionHashGlow"
        anchors.fill: glyph
        z: 1
        safeSource: glyph
        requestedVisible: control.visible && control.available && glyph.GraphicsInfo.api!==GraphicsInfo.Software
        stateOpacity: control.effectiveContentGlowOpacity
    }
    TrashRecycleGlyph {
        id: glyph
        objectName: "trashActionRecycleGlyph"
        anchors.centerIn: parent
        z: 2
        font.pixelSize: Math.max(1,Math.round(Math.min(control.width,control.height)*35/50))
        color: control.foregroundColor
    }
}
