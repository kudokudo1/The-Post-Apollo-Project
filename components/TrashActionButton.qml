import QtQuick

// Recoverable Trash action, never a permanent Burn and never a dock launcher.
// One canonical glyph and sampled HASH: white resting artwork/green light,
// red hover artwork/red light. Preserve the shared yellow hover and magenta
// press face. Interaction signals belong to the actual owner.
ActionButton {
    id: control
    label: "Trash"
    showLabel: false
    accentColor: Colors.green
    redActionFace: true
    redDismissPress: true
    idleForegroundColor: Colors.white
    hoverForegroundColor: Colors.red
    selectedForegroundColor: Colors.white
    keyboardSelectedForegroundColor: Colors.white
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
    TextHashGlow {
        id: hash
        objectName: "trashActionHashGlow"
        z: 1
        safeSource: glyph
        requestedVisible: control.visible && control.available && glyph.GraphicsInfo.api!==GraphicsInfo.Software
        foregroundColor: glyph.color
        preferredGlowColor: control.contentGlowColor
        property real stateOpacity: control.effectiveContentGlowOpacity
        opacity: stateOpacity
    }
    TrashRecycleGlyph {
        id: glyph
        objectName: "trashActionRecycleGlyph"
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 2
        z: 2
        font.pixelSize: Math.max(1,Math.round(Math.min(control.width,control.height)*35/50))
        color: control.foregroundColor
    }
}
