import QtQuick

// A local, explicitly sent Gallery still. The decoder never receives a
// source when the typed physical link or selected screen is no longer live.
Item {
    id: monitor
    required property bool allowed
    required property string selectedStill
    readonly property bool showing: allowed && still.status === Image.Ready
    readonly property bool failed: allowed && still.status === Image.Error
    Image {
        id: still
        objectName: "mediaDeckTrayCameraRcaStill"
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        visible: monitor.showing
        asynchronous: true
        cache: false
        sourceSize: Qt.size(640,480)
        source: monitor.allowed && monitor.selectedStill.startsWith("file:///") ? monitor.selectedStill : ""
        Accessible.role: Accessible.Graphic
        Accessible.name: "Camera Gallery picture through yellow RCA"
    }
}
