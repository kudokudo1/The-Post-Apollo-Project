import QtQuick

// Exact user-approved hollow V11A, shared by genuine Apollo Console surfaces.
// One hollow vector master, state assets change only pigment. The dock
// owner opens magenta; ordinary controls provide their existing resolved ink.
Image {
    objectName: "apolloConsoleArtwork"
    property bool consoleOwnerOpen: false
    // Only the Console's own SYSTEM navigation opts into the cyan idle master.
    property bool idleCyan: false
    // Transparent means idle and preserves the original multicolor art.
    property color buttonFaceInk: "transparent"
    readonly property string artworkState: Qt.colorEqual(buttonFaceInk, Colors.black) ? "pressed"
        : Qt.colorEqual(buttonFaceInk, Colors.orange) ? "hover"
        : consoleOwnerOpen || Qt.colorEqual(buttonFaceInk, Colors.magenta) ? "open" : "idle"
    source: Qt.resolvedUrl(artworkState === "pressed" ? "../assets/icons/apollo-console-pressed.svg"
        : artworkState === "hover" ? "../assets/icons/apollo-console-hover.svg"
        : artworkState === "open" ? "../assets/icons/apollo-console-open.svg"
        : idleCyan ? "../assets/icons/apollo-console-cyan.svg"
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
