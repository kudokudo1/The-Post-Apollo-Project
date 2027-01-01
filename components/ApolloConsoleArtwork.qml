import QtQuick

// Exact user-approved hollow V11A, shared by genuine Apollo Console surfaces.
// Preserve exact open-vector geometry and all accent/depth colors. Only the
// actual opened Console owner requests the magenta principal contour variant.
Image {
    objectName: "apolloConsoleArtwork"
    property bool consoleOwnerOpen: false
    source: Qt.resolvedUrl(consoleOwnerOpen ? "../assets/icons/apollo-console-open.svg"
                                              : "../assets/icons/apollo-console.svg")
    fillMode: Image.PreserveAspectFit
    asynchronous: false
    smooth: true
    mipmap: false
    readonly property bool artworkReady: status === Image.Ready
    readonly property real rasterScale: Math.max(1, Screen.devicePixelRatio)
    sourceSize.width: Math.max(1, Math.ceil(width * rasterScale))
    sourceSize.height: Math.max(1, Math.ceil(height * rasterScale))
}
