import QtQuick
import "../components"

// Small real hit boundary located in the existing rail gutter. Drag is
// measured in the stationary workspace coordinate system, not the moving
// handle, and changes only this specific rail.
Item{
    id:boundary
    required property string railId
    required property var workspace
    required property bool horizontalRail
    required property int direction
    readonly property bool highlighted:grip.containsMouse||grip.pressed||activeFocus
    objectName:"soulRailBoundary_"+railId
    z:6
    activeFocusOnTab:visible&&enabled
    Accessible.name:"Resize "+railId+" rail"
    Rectangle{
        anchors.centerIn:parent
        width:boundary.horizontalRail?Math.max(1,parent.width-4):1
        height:boundary.horizontalRail?1:Math.max(1,parent.height-4)
        color:boundary.highlighted?Colors.yellow:Colors.rose
        opacity:boundary.highlighted?1:.55
    }
    function step(delta){workspace.resizeRail(railId,workspace.railActual(railId)+delta*direction);}
    Keys.onPressed:event=>{
        const positive=horizontalRail?Qt.Key_Down:Qt.Key_Right,negative=horizontalRail?Qt.Key_Up:Qt.Key_Left;
        if(event.key===positive||event.key===negative){boundary.step(event.key===positive?4:-4);event.accepted=true;}
    }
    MouseArea{
        id:grip;anchors.fill:parent;hoverEnabled:true;preventStealing:true
        cursorShape:boundary.horizontalRail?Qt.SizeVerCursor:Qt.SizeHorCursor
        property real start:0
        property real extent:0
        function axis(mouse){const p=mapToItem(boundary.workspace,mouse.x,mouse.y);return boundary.horizontalRail?p.y:p.x;}
        onPressed:mouse=>{boundary.forceActiveFocus();start=axis(mouse);extent=boundary.workspace.railActual(boundary.railId);}
        onPositionChanged:mouse=>{if(pressed)boundary.workspace.resizeRail(boundary.railId,Math.round(extent+(axis(mouse)-start)*boundary.direction));}
    }
}
