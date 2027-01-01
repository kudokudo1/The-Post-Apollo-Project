import QtQuick

// The shared live dock artwork, with its already-authored magenta palette.
// Angles are supplied by the real owner; this control owns no time source.
Item {
    id: control
    objectName: "importantClockArtwork"
    required property var angles
    property bool activeInk: false
    property bool hoverInk: false
    property bool pressedInk: false
    DockAnalogClockFace {
        id: icon
        anchors.fill: parent
        angles: control.angles
        open: control.activeInk && !control.pressedInk
        weighted: true
        hovered: control.hoverInk && !control.activeInk && !control.pressedInk
        pressed: control.pressedInk
    }
    ArtworkHashGlow {
        objectName: "importantClockHash"
        anchors.fill: icon
        safeSource: icon
        requestedVisible: control.visible && !control.pressedInk
        z: -1
    }
}
