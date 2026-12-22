import QtQuick

// One shallow, signal-cyan RJ45 face for every mount. Its lower stepped opening
// and eight contacts are artwork; this item owns no claim or network state.
Item {
    id: jack
    property real portScale: .8
    implicitWidth: 28 * portScale
    implicitHeight: 16 * portScale
    width: implicitWidth
    height: implicitHeight
    readonly property string connectorKind: "ethernet"
    readonly property point contactCenter: seatPoint
    // Port adapters map this shoulder seat through their real mount rotation.
    readonly property point seatPoint: Qt.point(width/2,height*7.7/16)
    readonly property real paintedEdge: height
    Accessible.role: Accessible.Graphic
    Accessible.name: "Ethernet RJ45 socket (physical patch)"
    Image {
        anchors.fill:parent
        source:"../assets/icons/apollosong-rj45-socket.svg"
        sourceSize:Qt.size(Math.ceil(width*3),Math.ceil(height*3))
        fillMode:Image.PreserveAspectFit
        smooth:true
    }
}
