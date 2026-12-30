import QtQuick
import "../components"
import "CreationStationCanvasTransform.js" as Transform

// Shared editor interaction, mounted over the actual Canvas paint. No geometry
// lives here: the Canvas draft owns every committed move or resize.
Item {
    id: editor
    objectName:"creationStationCanvasTransform"
    required property var draft
    required property string modeId
    required property var camera
    signal beginCamera()
    signal endCamera()
    property var gesture:null
    readonly property string kind:modeId==="layers"&&draft.positiveLayers.length?"positive":modeId==="holes"&&draft.negativeHoles.length?"negative":"shape"
    readonly property var targets:kind==="shape"?draft.shapes.map(s=>({id:s.id,record:s,shape:s})):
        (kind==="positive"?draft.positiveLayers:draft.negativeHoles).map(l=>({id:l.id,record:l,shape:draft.selectedShape}))
    readonly property string selectedId:kind==="positive"?draft.selectedPositiveId:kind==="negative"?draft.selectedNegativeId:draft.selectedShapeId
    readonly property var selectedTarget:targets.find(t=>t.id===selectedId)||null
    readonly property var selectedRect:selectedTarget?rect(selectedTarget):null
    readonly property bool interacting:!!gesture
    property bool aspectLocked:false
    function rect(t){return kind==="shape"?Transform.shapeRect(t.record):Transform.childRect(t.shape,t.record,kind);}
    function px(x){return width/2+(x-camera.cx)*camera.scale;}
    function py(y){return height/2+(y-camera.cy)*camera.scale;}
    function begin(t,handle,p){
        if(!t||!camera.scale||gesture)return false;
        forceActiveFocus();
        const k=kind;
        const r=rect(t);
        if(!draft.selectTransformTarget(k,t.shape.id,t.id))return false;
        draft.beginHistoryGesture?.();
        beginCamera();
        gesture={kind:k,shape:t.shape,id:t.id,record:t.record,rect:r,handle:handle,x:p.x,y:p.y,scale:camera.scale};
        return true;
    }
    function move(p,mods){
        const g=gesture;if(!g)return;
        const shift=!!(mods&Qt.ShiftModifier),alt=!!(mods&Qt.AltModifier);
        const r=Transform.resize(g.rect,g.handle,(p.x-g.x)/g.scale,(p.y-g.y)/g.scale,shift!==aspectLocked,alt,Transform.limits(g.shape,g.kind));
        if(!r)return;
        const patch=g.kind==="shape"?Transform.shapePatch(r,g.shape,g.handle,alt):Transform.childPatch(r,g.shape,g.kind);
        draft.transformTarget(g.kind,g.shape.id,g.id,patch);
    }
    function finish(){if(!gesture)return;gesture=null;draft.endHistoryGesture?.();endCamera();}
    onModeIdChanged:finish()
    Component.onDestruction:if(gesture&&draft){gesture=null;draft.endHistoryGesture?.()}
    HoverHandler {id:hover}
    Repeater {
        model:editor.targets.length
        delegate:Item {
            id: target
            required property int index
            readonly property var targetRecord:editor.targets[index]||null
            readonly property var box:targetRecord?editor.rect(targetRecord):null
            x:box?editor.px(box.cx)-width/2:0
            y:box?editor.py(box.cy)-height/2:0
            width:box?box.w*editor.camera.scale:0
            height:box?box.h*editor.camera.scale:0
            rotation:box?box.rotation:0
            visible:!!box
            MouseArea {
                objectName:target.targetRecord?"canvasTransformMove_"+target.targetRecord.id:""
                anchors.fill:parent
                cursorShape:Qt.SizeAllCursor
                acceptedButtons:Qt.LeftButton
                preventStealing:true
                onPressed:m=>{m.accepted=editor.begin(target.targetRecord,"move",mapToItem(editor,m.x,m.y));}
                onPositionChanged:m=>{if(pressed)editor.move(mapToItem(editor,m.x,m.y),m.modifiers);}
                onReleased:editor.finish()
                onCanceled:editor.finish()
            }
        }
    }
    Item {
        id: selectedBox
        objectName:"creationStationCanvasTransformSelection"
        readonly property var box:editor.selectedRect
        x:box?editor.px(box.cx)-width/2:0
        y:box?editor.py(box.cy)-height/2:0
        width:box?box.w*editor.camera.scale:0
        height:box?box.h*editor.camera.scale:0
        rotation:box?box.rotation:0
        z:10
        visible:!!box&&(hover.hovered||editor.interacting)
        Rectangle {anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.magenta;opacity:.8}
        Repeater {
            model:[{id:"nw",x:0,y:0,cursor:Qt.SizeFDiagCursor},{id:"n",x:.5,y:0,cursor:Qt.SizeVerCursor},
                {id:"ne",x:1,y:0,cursor:Qt.SizeBDiagCursor},{id:"e",x:1,y:.5,cursor:Qt.SizeHorCursor},
                {id:"se",x:1,y:1,cursor:Qt.SizeFDiagCursor},{id:"s",x:.5,y:1,cursor:Qt.SizeVerCursor},
                {id:"sw",x:0,y:1,cursor:Qt.SizeBDiagCursor},{id:"w",x:0,y:.5,cursor:Qt.SizeHorCursor}]
            delegate:Rectangle {
                required property var modelData
                objectName:"canvasTransformHandle_"+modelData.id
                x:selectedBox.width*modelData.x-width/2;y:selectedBox.height*modelData.y-height/2
                width:8;height:8;color:Colors.dark;border.width:1;border.color:Colors.cyan
                MouseArea {
                    anchors.centerIn:parent;width:14;height:14
                    cursorShape:parent.modelData.cursor
                    acceptedButtons:Qt.LeftButton;preventStealing:true
                    onPressed:m=>{m.accepted=editor.begin(editor.selectedTarget,parent.modelData.id,mapToItem(editor,m.x,m.y));}
                    onPositionChanged:m=>{if(pressed)editor.move(mapToItem(editor,m.x,m.y),m.modifiers);}
                    onReleased:editor.finish()
                    onCanceled:editor.finish()
                }
            }
        }
    }
}

