import QtQuick
import "../components"

// One optical line owned by the rail, not by either adjacent pane.
// The two real resize hit zones remain separate from this visual.
Item {
    id:line
    required property bool horizontalRail
    required property color ink
    property real axisOrigin:horizontalRail?x:y
    readonly property real axisLength:horizontalRail?width:height
    readonly property real crossLength:horizontalRail?height:width
    readonly property real coreOffset:Math.round(axisOrigin+(axisLength-1)/2)-axisOrigin
    clip:true
    PrismBorderGlow {
        x:line.horizontalRail?line.coreOffset:(line.width-width)/2
        y:line.horizontalRail?(line.height-height)/2:line.coreOffset
        width:line.horizontalRail?1:Math.max(1,line.crossLength-4)
        height:line.horizontalRail?Math.max(1,line.crossLength-4):1
        verticalDivider:line.horizontalRail
        flameMode:true;divider:true;solidMode:true;solidColor:line.ink
        compact:true;strength:.45
    }
    Rectangle {
        objectName:"soulPaneBoundaryCore"
        x:line.horizontalRail?line.coreOffset:(line.width-width)/2
        y:line.horizontalRail?(line.height-height)/2:line.coreOffset
        width:line.horizontalRail?1:Math.max(1,line.width-4)
        height:line.horizontalRail?Math.max(1,line.height-4):1
        color:line.ink
    }
}
