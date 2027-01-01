import QtQuick

// The approved V16 flat B2 flip-key (no blade reflection). No role palette or duplicate glyph
// alters its ink; the surrounding control owns interaction and state feedback.
Image {
    id: artwork
    objectName: "openKeyArtwork"
    property bool horizontal: false
    property bool rightFacing: false
    readonly property string artworkVariant: rightFacing ? "right" : (horizontal ? "horizontal" : "diagonal")
    source: Qt.resolvedUrl("../assets/icons/open-key-" + artworkVariant + ".svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
