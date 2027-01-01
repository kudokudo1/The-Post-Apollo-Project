import QtQuick

// One approved multi-ink board in three optical masters. Select from the
// actual displayed logical extent, never from display DPI or widget size.
// Callers still own interaction, rim/hover and layout.
Image {
    id: artwork
    objectName: "settingsBoardArtwork"
    readonly property real opticalSize: Math.min(width,height)
    readonly property string opticalMaster: opticalSize<=24?"compact":opticalSize<=36?"weighted":"detailed"
    // Catalogue / original specimens retain approved mixed ink. Important
    // controls use identical geometry with a magenta relief palette.
    property bool importantInk: false
    property bool idleCyan: false
    property bool hoverInk: false
    property bool pressedInk: false
    property bool hoverContrast: false
    source: Qt.resolvedUrl("../assets/icons/settings-board"
        +(opticalMaster==="compact"?"-compact":opticalMaster==="weighted"?"-weighted":"")
        +(pressedInk?"-pressed":importantInk?"-magenta":hoverInk?(hoverContrast?"-orange-contrast":"-orange"):idleCyan?"-cyan":"")+".svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
