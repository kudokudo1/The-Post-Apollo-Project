import QtQuick
import "../components"
import "MediaDeckJackDimensions.js" as JackDimensions

// One collar asset regardless of mounting plane. The piece stays on the case.
Item {
    id: socket
    property bool horizontal: false
    property real portScale: 1
    property url artworkSource: "../assets/icons/hifi-fixed-jack-socket.svg"
    width: (horizontal ? JackDimensions.collarSpan : JackDimensions.collarDepth) * portScale
    height: (horizontal ? JackDimensions.collarDepth : JackDimensions.collarSpan) * portScale
    readonly property real seatGuideOffset: (JackDimensions.collarDepth + .5) * portScale
    // The side-mounted SVG puts its painted contact about half a pixel
    // into the six-pixel body. Reuse that lip for external plug seating.
    readonly property real paintedLeftLip: width / 12
    // Horizontal rotation adds a half-pixel optical offset; include the
    // common SVG's .4-unit outer stroke when measuring the actual lip.
    readonly property real paintedBottomLip: height * (6.4 / 6)
    property point contactCenter: horizontal
        ? Qt.point(width/2,paintedBottomLip) : Qt.point(paintedLeftLip,height/2)
    property point contactOutward: horizontal ? Qt.point(0,1) : Qt.point(-1,0)
    // Keep the field's historical acquisition point distinct from the face
    // where the fully seated shoulder and pin are painted.
    property point acquisitionPoint: Qt.point(width/2,height/2)
    readonly property real leftMountX: 1 - width
    property string levelLight: "idle"
    readonly property color statusLamp: levelLight === "muted" ? Colors.red
        : levelLight === "live" ? Colors.green : "transparent"
    Loader {
        objectName: "mediaDeckSocketSeamStatus"
        z: 1
        anchors.centerIn: parent
        width: Math.max(1, Math.min(24, (socket.horizontal ? socket.width : socket.height) * .90))
        height: Math.max(4, socket.horizontal ? socket.height + 4 : socket.width + 4)
        rotation: socket.horizontal ? 0 : -90
        active: socket.visible && socket.statusLamp.a > 0
        visible: active
        sourceComponent: MediaDeckSocketSeamLight { lamp: socket.statusLamp }
    }
    readonly property alias status: art.status
    readonly property alias source: art.source

    Image {
        id: art
        objectName: "mediaDeckJackCollarArt"
        source: socket.artworkSource
        width: socket.horizontal ? socket.height : socket.width
        height: socket.horizontal ? JackDimensions.collarSpan * socket.height / JackDimensions.collarDepth : socket.height
        anchors.centerIn: parent
        anchors.verticalCenterOffset: socket.horizontal ? socket.height / 12 : 0
        rotation: socket.horizontal ? -90 : 0
        sourceSize: Qt.size(JackDimensions.collarDepth * 4, JackDimensions.collarSpan * 4)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
