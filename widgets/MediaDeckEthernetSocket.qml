import QtQuick

// A passive mount for future hardware; parent maps the exact painted lip to its output.
Image {
    id: socket
    readonly property string connectorKind: "ethernet"
    readonly property point contactCenter: Qt.point(width/2,(height-paintedHeight)/2 + paintedHeight*11/12)
    width: 30
    height: 12
    fillMode: Image.PreserveAspectFit
    source: "../assets/icons/apollosong-rj45-socket.svg"
    sourceSize: Qt.size(90,36)
    Accessible.role: Accessible.Graphic
    Accessible.name: "Ethernet RJ45 socket (visual only)"
}
