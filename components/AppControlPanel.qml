import QtQuick
import Quickshell
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "../widgets/WidgetPositionPolicy.js" as Position

// The preview and the live workbench occupy the same compositor rectangle.
PanelWindow {
    id: panel
    readonly property int chassisInset: 12
    readonly property int managedHeaderHeight: 56
    readonly property int standardWidth: 834
    readonly property int standardHeight: 674 + managedHeaderHeight
    property int chassisSizeTick: 0
    property bool chassisResizeLocked: true
    property var chassisPlacement:null
    // Read-only cold-preview projection, not another placement writer.
    function previewPlacement(requested){
        if(!screen||!requested||requested.output!==screen.name)return null;
        const target=Position.resolve({x:0,y:0,width:screen.width,height:screen.height},{width:implicitWidth,height:implicitHeight},requested);
        return target.ok?{left:target.x,top:target.y}:null;
    }
    readonly property var chassisResizeStops: [
        { tick: 0, label: "STANDARD" }, { tick: 33, label: "LARGE" },
        { tick: 67, label: "WIDER" }, { tick: 100, label: "MAX" }
    ]
    readonly property int maxChassisWidth: Math.max(standardWidth,
        Math.min(1200, screen ? screen.width - 2 : standardWidth))
    readonly property int maxChassisHeight: Math.max(standardHeight,
        Math.min(920, screen ? screen.height : standardHeight))
    // Below the old fixed size, preserve its existing viewport instead of
    // exposing a control that would make the confirmation/detail panes narrower.
    readonly property bool chassisCanGrow: !!screen
        && screen.width >= standardWidth + 2 && screen.height >= standardHeight
        && (maxChassisWidth > standardWidth || maxChassisHeight > standardHeight)
    readonly property var chassisGeometry: ResizeCurve.sample(
        chassisCanGrow ? chassisSizeTick : 0,
        chassisResizeStops.map(stop => ({
            tick: stop.tick,
            width: standardWidth + Math.round((maxChassisWidth - standardWidth) * stop.tick / 100),
            height: standardHeight + Math.round((maxChassisHeight - standardHeight) * stop.tick / 100)
        })))
    function requestChassisSizeTick(tick) {
        if (chassisResizeLocked || !chassisCanGrow || !ResizeCurve.validTick(tick))
            return false;
        chassisSizeTick = tick;
        return true;
    }
    implicitWidth: chassisGeometry?.width ?? standardWidth
    implicitHeight: chassisGeometry?.height ?? standardHeight
    anchors { top: true; left: true }
    margins { top:chassisPlacement?chassisPlacement.top:-3; left:chassisPlacement?chassisPlacement.left:2 }
    color: "transparent"
    surfaceFormat.opaque: false
}
