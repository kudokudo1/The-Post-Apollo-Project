import QtQuick

// One approved multi-ink board. Keep the transparent SVG's real relief and
// native colors; callers own interaction, rim/hover and layout.
Image {
    id: artwork
    objectName: "settingsBoardArtwork"
    source: Qt.resolvedUrl("../assets/icons/settings-board.svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
