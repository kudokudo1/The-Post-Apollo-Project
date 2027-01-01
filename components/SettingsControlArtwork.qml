import QtQuick

// One crisp, transparent native vector and one independent safe RGB hash.
Item {
    id: control
    objectName: "settingsControlArtwork"
    SettingsArtwork {
        id: icon
        anchors.fill: parent
        importantInk: true
    }
    ArtworkHashGlow {
        objectName: "settingsControlHash"
        anchors.fill: icon
        safeSource: icon
        requestedVisible: control.visible
        z: -1
    }
}
