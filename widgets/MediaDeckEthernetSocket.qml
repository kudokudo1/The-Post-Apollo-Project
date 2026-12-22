import QtQuick

// One shallow, signal-cyan RJ45 face for every mount. Its lower stepped opening
// and eight contacts are artwork; this item owns no claim or network state.
Item {
    id: jack
    property real portScale: .8
    readonly property real artworkWidth: 28
    readonly property real artworkHeight: 9.2
    readonly property real artworkSeatY: 7.7
    implicitWidth: artworkWidth * portScale
    implicitHeight: artworkHeight * portScale
    width: implicitWidth
    height: implicitHeight
    readonly property string connectorKind: "ethernet"
    readonly property point contactCenter: seatPoint
    // Retain the exact shoulder stop at the lower contact cutout. The
    // frame and interior slot are flatter but the male end does not shift.
    readonly property real socketPaintHeight: Math.min(height, width * artworkHeight / artworkWidth)
    readonly property point seatPoint: Qt.point(width/2,(height-socketPaintHeight)/2
        + socketPaintHeight * artworkSeatY / artworkHeight)
    readonly property real paintedEdge: height
    Accessible.role: Accessible.Graphic
    Accessible.name: "Ethernet RJ45 socket (physical patch)"
    Image {
        id: face
        anchors.centerIn: parent
        width: jack.socketPaintHeight * jack.artworkWidth / jack.artworkHeight
        height: jack.socketPaintHeight
        source: "../assets/icons/apollosong-rj45-socket.svg"
        sourceSize: Qt.size(Math.ceil(width*3),Math.ceil(height*3))
        fillMode: Image.Stretch
        smooth:true
    }
}
