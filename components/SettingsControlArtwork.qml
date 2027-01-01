import QtQuick

// One crisp, transparent native vector and one independent safe RGB hash.
Item {
    id: control
    objectName: "settingsControlArtwork"
    property bool activeInk: false
    property bool hoverInk: false
    SettingsArtwork {
        id: icon
        anchors.fill: parent
        importantInk: control.activeInk
        hoverInk: control.hoverInk && !control.activeInk
    }
    ArtworkHashGlow {
        objectName: "settingsControlHash"
        anchors.fill: icon
        safeSource: icon
        requestedVisible: control.visible
        z: -1
    }
}
