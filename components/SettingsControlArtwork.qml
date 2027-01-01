import QtQuick

// One crisp, transparent native vector and one independent safe RGB hash.
Item {
    id: control
    objectName: "settingsControlArtwork"
    property bool activeInk: false
    property bool idleCyan: false
    property bool hoverInk: false
    property bool pressedInk: false
    property bool hoverContrast: false
    SettingsArtwork {
        id: icon
        anchors.fill: parent
        idleCyan: control.idleCyan
        pressedInk: control.pressedInk
        importantInk: control.activeInk && !control.pressedInk
        hoverInk: control.hoverInk && !control.activeInk && !control.pressedInk
        hoverContrast: control.hoverContrast
    }
    ArtworkHashGlow {
        objectName: "settingsControlHash"
        anchors.fill: icon
        safeSource: icon
        requestedVisible: control.visible && !control.pressedInk
        z: -1
    }
}
