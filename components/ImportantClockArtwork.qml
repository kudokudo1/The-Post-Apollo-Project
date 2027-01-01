import QtQuick

// The shared live dock artwork, with its already-authored magenta palette.
// Angles are supplied by the real owner; this control owns no time source.
Item {
    id: control
    objectName: "importantClockArtwork"
    required property var angles
    DockAnalogClockFace {
        id: icon
        anchors.fill: parent
        angles: control.angles
        open: true
    }
    ArtworkHashGlow {
        objectName: "importantClockHash"
        anchors.fill: icon
        safeSource: icon
        requestedVisible: control.visible
        z: -1
    }
}
