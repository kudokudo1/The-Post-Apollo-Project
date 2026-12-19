import QtQuick

// One collar asset regardless of mounting plane. The piece stays on the case.
Item {
    id: socket
    property bool horizontal: false
    readonly property alias status: art.status
    readonly property alias source: art.source

    Image {
        id: art
        source: "../assets/icons/hifi-fixed-jack-socket.svg"
        width: socket.horizontal ? socket.height : socket.width
        height: socket.horizontal ? 22 * socket.height / 6 : socket.height
        anchors.centerIn: parent
        anchors.verticalCenterOffset: socket.horizontal ? socket.height / 12 : 0
        rotation: socket.horizontal ? -90 : 0
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
