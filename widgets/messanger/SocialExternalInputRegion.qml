import QtQuick
import Quickshell
// Candidate-only region. The owner must explicitly roll back held state.
Region {
    id: root
    property var layout: null
    readonly property bool usable: !!layout && (layout.state === "V1" || layout.state === "V2")
    readonly property alias headerRegion: headerBand
    x: usable ? layout.rail.x : 0
    y: usable ? layout.rail.y : 0
    width: usable ? layout.rail.width : 0
    height: usable ? layout.rail.height : 0
    Region {
        id: headerBand
        x: root.usable ? root.layout.band.x : 0
        y: root.usable ? root.layout.band.y : 0
        width: root.usable ? root.layout.band.width : 0
        height: root.usable ? root.layout.band.height : 0
        intersection: Intersection.Combine
    }
}
