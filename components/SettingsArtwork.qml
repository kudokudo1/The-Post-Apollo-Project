import QtQuick

// One approved multi-ink board in three optical masters. Select from the
// actual displayed logical extent, never from display DPI or widget size.
// Callers still own interaction, rim/hover and layout.
Image {
    id: artwork
    objectName: "settingsBoardArtwork"
    readonly property real opticalSize: Math.min(width,height)
    readonly property string opticalMaster: opticalSize<=24?"compact":opticalSize<=36?"weighted":"detailed"
    source: Qt.resolvedUrl(opticalMaster==="compact"?"../assets/icons/settings-board-compact.svg"
        :opticalMaster==="weighted"?"../assets/icons/settings-board-weighted.svg"
        :"../assets/icons/settings-board.svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
