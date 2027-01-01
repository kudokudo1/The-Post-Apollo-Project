import QtQuick

// The approved Rev07 flip-key, Variant B. No role palette or duplicate glyph
// alters its ink; the surrounding control owns interaction and state feedback.
Image {
    id: artwork
    objectName: "openKeyArtwork"
    property bool horizontal: false
    source: Qt.resolvedUrl("../assets/icons/open-key-" + (horizontal ? "horizontal" : "diagonal") + ".svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
