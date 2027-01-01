import QtQuick

// Exact approved V16 geometry. Only the silver structural front changes with
// button state; projected depth, colored markers and true holes stay intact.
Image {
    id: artwork
    objectName: "openKeyArtwork"
    property bool horizontal: false
    property bool rightFacing: false
    readonly property string artworkVariant: rightFacing ? "right" : (horizontal ? "horizontal" : "diagonal")
    property string inkState: ""
    source: Qt.resolvedUrl("../assets/icons/open-key-" + artworkVariant + (inkState ? "-" + inkState : "") + ".svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
