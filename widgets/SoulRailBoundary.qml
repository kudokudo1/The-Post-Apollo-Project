import QtQuick
import QtQuick.Controls as Controls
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
    readonly property string lockKey:workspace.draft.railBoundaryKey(railId)
    readonly property bool locked:workspace.draft.boundaryLocked(lockKey)
    readonly property bool highlighted:grip.containsMouse||grip.pressed||activeFocus
    objectName:"soulRailBoundary_"+railId
    z:6
    activeFocusOnTab:visible&&enabled
    Accessible.name:"Resize "+railId+" rail; "+(locked?"locked, middle-click to unlock":"middle-click to lock")
    Controls.ToolTip.visible:grip.containsMouse&&!grip.pressed
    Controls.ToolTip.delay:600
    Controls.ToolTip.text:locked?"LOCKED · MIDDLE-CLICK TO UNLOCK":"MIDDLE-CLICK TO LOCK"
    Rectangle{
        anchors.centerIn:parent
        width:boundary.horizontalRail?Math.max(1,parent.width-4):1
        height:boundary.horizontalRail?1:Math.max(1,parent.height-4)
        color:boundary.locked?Colors.magenta:boundary.highlighted?Colors.yellow:Colors.rose
        opacity:boundary.locked||boundary.highlighted?1:.55
    }
    function step(delta){if(locked)return false;return workspace.resizeRail(railId,workspace.railActual(railId)+delta*direction);}
    Keys.onPressed:event=>{
        const positive=horizontalRail?Qt.Key_Down:Qt.Key_Right,negative=horizontalRail?Qt.Key_Up:Qt.Key_Left;
        if(event.key===positive||event.key===negative){boundary.step(event.key===positive?4:-4);event.accepted=true;}
    }
    MouseArea{
        id:grip;anchors.fill:parent;hoverEnabled:true;preventStealing:true;acceptedButtons:Qt.LeftButton|Qt.MiddleButton
        cursorShape:boundary.locked?Qt.ForbiddenCursor:boundary.horizontalRail?Qt.SizeVerCursor:Qt.SizeHorCursor
        property real start:0
        property real extent:0
        property bool resizing:false
        function axis(mouse){const p=mapToItem(boundary.workspace,mouse.x,mouse.y);return boundary.horizontalRail?p.y:p.x;}
        onPressed:mouse=>{
            boundary.forceActiveFocus();resizing=mouse.button===Qt.LeftButton&&!boundary.locked;
            if(resizing){start=axis(mouse);extent=boundary.workspace.railActual(boundary.railId);}
            mouse.accepted=true;
        }
        onPositionChanged:mouse=>{if(resizing&&(pressedButtons&Qt.LeftButton)&&!boundary.locked)boundary.workspace.resizeRail(boundary.railId,Math.round(extent+(axis(mouse)-start)*boundary.direction));}
        onReleased:mouse=>{resizing=false;mouse.accepted=true;}
        onCanceled:resizing=false
        onClicked:mouse=>{if(mouse.button===Qt.MiddleButton){boundary.workspace.draft.toggleBoundaryLock(boundary.lockKey);mouse.accepted=true;}}
    }
}
