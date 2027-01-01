import QtQuick

// Actual ActionButton input/state owner, not an additional click surface.
// Keep a useful caption where the existing menu has room for one.
ActionButton {
    id: button
    Accessible.name: label.length ? label : "Settings"
    settingsFace: true
    unavailableBorderOpacity: 0.42
    unavailableContentOpacity: 0.44
    readonly property bool captioned: showLabel && label.length>0
    readonly property real boardGap: captioned ? 4 : 0
    readonly property real captionExtent: captioned ? Math.min(Math.max(0,width-boardSize-boardGap-8),labelItem.implicitWidth) : 0
    readonly property real combinedExtent: boardSize+boardGap+captionExtent
    readonly property real boardSize: Math.max(1, Math.min(height-4,
        showLabel && label.length ? Math.min(26, width*.30) : width-4))
    contentPadding: showLabel && label.length ? boardSize + 8 : 8
    labelCenterOffsetX: captioned ? (boardSize+boardGap)/2 : 0
    contentGlowEnabled: showLabel && label.length
    SettingsControlArtwork {
        activeInk: button.selected
        hoverInk: button.hovered
        width: button.boardSize; height: width
        anchors.verticalCenter: parent.verticalCenter
        x: (parent.width-button.combinedExtent)/2
    }
}
