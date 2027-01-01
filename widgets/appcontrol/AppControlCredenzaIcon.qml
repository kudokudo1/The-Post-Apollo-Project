import QtQuick

// Compact monochrome derivative of the approved Shelf S.47 cabinet.
Image {
    id: icon
    property bool pressed: false
    width: 28
    height: 26
    source: visible ? Qt.resolvedUrl("../../assets/icons/appcontrol-credenza" + (pressed ? "-pressed" : "") + ".svg") : ""
    fillMode: Image.PreserveAspectFit
    sourceSize: Qt.size(56, 52)
    smooth: true
    Accessible.role: Accessible.Graphic
    Accessible.name: "Credenza"
}
