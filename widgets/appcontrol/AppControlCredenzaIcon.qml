import QtQuick

// Exact approved Shelf S.47 cabinet, including all shelves, objects, depth and stars.
// Only compact transparent margins and semantic state pigment differ from dock.
Image {
    id: icon
    // Detail headers use selected/magenta; rail supplies actual mode state.
    property string tone: "selected"
    readonly property string assetSuffix: tone === "pressed" ? "-pressed"
        : tone === "idle" ? "-cyan" : tone === "hover" ? "-orange" : ""
    width: 28
    height: 26
    source: visible ? Qt.resolvedUrl("../../assets/icons/appcontrol-credenza" + assetSuffix + ".svg") : ""
    fillMode: Image.PreserveAspectFit
    sourceSize: Qt.size(56, 52)
    smooth: true
    Accessible.role: Accessible.Graphic
    Accessible.name: "Credenza"
}
