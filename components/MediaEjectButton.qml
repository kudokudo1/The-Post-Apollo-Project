import QtQuick

// Shared sampled/engraved PX-5 Eject hardware. This component only paints
// the actual key and retains ActionButton input; callers own exact media
// admission, ticket validation, requested action and completion receipt.
ActionButton {
    id: key
    property var ejectMaterial: Colors.forestPlastic("post-apollo-black")
    property bool moldedKeys: true
    property bool restartWarning: false
    readonly property bool lit: available || keepVerifiedMoldedGlow
    idleFillColor: ejectMaterial.base
    idleBorderColor: ejectMaterial.edge
    raisedUnavailableMoldedCap: true
    moldedInkStates: moldedKeys
    plasticMaterial: moldedKeys ? ejectMaterial : null
    showLabel: false
    moldedStateGlowUsesConfiguredColors: true
    idleContentGlowColor: Colors.red
    hoverContentGlowColor: Colors.red
    pressedContentGlowColor: Colors.red
    selectedContentGlowColor: Colors.red
    keyboardSelectedContentGlowColor: Colors.red
    hoverBorderColor: Colors.red
    pressedBorderColor: Colors.red
    contentGlowIdleOpacity: lit ? (restartWarning ? 0.74 : 0.50) : 0
    contentGlowHoverOpacity: restartWarning ? 0.83 : 0.64
    Accessible.role: Accessible.Button
    MediaTransportGlyph {
        objectName: "mediaDeckEjectArtwork"
        anchors.centerIn: parent
        width: Math.max(0, Math.min(key.artworkFaceWidth, key.artworkFaceHeight) - 3)
        height: width
        symbol: "eject"
        ink: key.lit && !key.pressed ? Colors.white : Colors.black
        engravedCut: key.ejectMaterial.recess
        engravedLip: Qt.alpha(key.ejectMaterial.highlight, 0.45)
    }
}
