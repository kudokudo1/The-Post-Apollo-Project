import QtQuick

// Actual ActionButton input/state owner, not an additional click surface.
// Keep a useful caption where the existing menu has room for one.
ActionButton {
    id: button
    Accessible.name: label.length ? label : "Settings"
    readonly property real boardSize: Math.max(1, Math.min(height-4,
        showLabel && label.length ? Math.min(26, width*.30) : width-4))
    contentPadding: showLabel && label.length ? boardSize + 8 : 8
    labelCenterOffsetX: showLabel && label.length ? boardSize/2 : 0
    contentGlowEnabled: showLabel && label.length
    SettingsArtwork {
        width: button.boardSize; height: width
        anchors.verticalCenter: parent.verticalCenter
        x: button.showLabel && button.label.length ? 3 : (parent.width-width)/2
    }
}
