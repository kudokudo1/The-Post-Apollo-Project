import QtQuick
import "../components"
import "SoulRulerFramePolicy.js" as Guide
import "SoulFolderPolicy.js" as Folders

Item{
    id:root
    required property var doc
    required property var board
    required property var guideLayer
    required property real zoom
    required property real offsetX
    required property real offsetY
    required property bool operation
    readonly property var actual:guideLayer?.rulerFrame
    property var pending:null
    readonly property var recipe:pending??actual
    readonly property bool selected:doc.selectedId===board?.id&&board.selectedLayerId===guideLayer?.id&&!board.selectedFolderId
    readonly property bool editable:operation&&selected&&!guideLayer?.positionLocked&&!Folders.locked(board,guideLayer)&&!doc.transformActive
    visible:Guide.valid(recipe)&&Folders.visible(board,guideLayer)&&opacity>0
    opacity:((guideLayer?.opacity??0)/100)*(Folders.ancestors(board,guideLayer)??[]).reduce((a,f)=>a*(f.opacity??100)/100,1)
    Canvas{
        id:wire;objectName:"soulRulerFrameWire_"+root.guideLayer?.id;anchors.fill:parent;enabled:false;renderTarget:Canvas.Image
        Connections{target:root;function onRecipeChanged(){wire.requestPaint()}function onZoomChanged(){wire.requestPaint()}function onOffsetXChanged(){wire.requestPaint()}function onOffsetYChanged(){wire.requestPaint()}function onSelectedChanged(){wire.requestPaint()}}
        Component.onCompleted:requestPaint();onAvailableChanged:if(available)requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
        onPaint:{
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
            c.strokeStyle=root.recipe?.snap?Colors.yellow:Colors.cyan;c.lineWidth=1.5;c.beginPath();
            for(const s of Guide.segments(root.recipe)){c.moveTo(s[0][0]*root.zoom-root.offsetX,s[0][1]*root.zoom-root.offsetY);c.lineTo(s[1][0]*root.zoom-root.offsetX,s[1][1]*root.zoom-root.offsetY);}
            c.stroke();
        }
    }
    Repeater{
        model:2
        Rectangle{
            required property int index
            objectName:"soulRulerFrameHandle_"+index+"_"+root.guideLayer?.id
            visible:root.operation&&root.selected&&Guide.valid(root.recipe)
            width:10;height:10;x:(root.recipe?.points[index][0]??0)*root.zoom-root.offsetX-width/2;y:(root.recipe?.points[index][1]??0)*root.zoom-root.offsetY-height/2
            border.width:1;border.color:Colors.white;color:Colors.dark;opacity:root.editable?1:.45
            MouseArea{
                anchors.fill:parent;anchors.margins:-3;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.CrossCursor
                property point start;property var original:null
                onPressed:m=>{original=root.doc.copy(root.actual);start=mapToItem(root,m.x,m.y);root.pending=original;}
                onPositionChanged:m=>{if(!original)return;const p=mapToItem(root,m.x,m.y),a=original.points[parent.index];const next=Guide.pointEdit(original,parent.index,a[0]+(p.x-start.x)/root.zoom,a[1]+(p.y-start.y)/root.zoom);if(next)root.pending=next;}
                onReleased:{const from=original,to=root.pending;original=null;root.pending=null;if(from&&to)root.doc.setRulerFrame(root.board.id,root.guideLayer.id,from,to);}
                onCanceled:{original=null;root.pending=null;}
            }
        }
    }
}
