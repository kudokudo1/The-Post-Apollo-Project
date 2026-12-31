import QtQuick
import "../components"
import "SoulPerspectiveLayerPolicy.js" as Perspective
import "SoulFolderPolicy.js" as Folders

Item {
    id:root
    required property var doc
    required property var board
    required property var guideLayer
    required property real zoom
    required property real offsetX
    required property real offsetY
    required property bool operation
    property bool showAxes:false
    property bool snapTargetHover:false
    readonly property real documentWidth:doc.boardWidth(board)
    readonly property real documentHeight:doc.boardHeight(board)
    readonly property bool selected:doc.selectedId===board.id&&board.selectedLayerId===guideLayer?.id&&!board.selectedFolderId
    readonly property bool editable:operation&&selected&&!Folders.locked(board,guideLayer)&&!doc.transformActive
    readonly property var actual:guideLayer?.perspective3d
    property var pending:null
    property var scenePreview:null
    signal stagePreview(var value)
    signal pickRequested(point logicalPoint)
    onPendingChanged:if(actual?.role==="stage")stagePreview(pending?{id:guideLayer?.id,value:pending}:null)
    readonly property var stageLayer:Perspective.stageFor(doc.layerList(board),guideLayer)
    readonly property bool stageVisible:!!stageLayer&&Folders.visible(board,stageLayer)&&stageLayer.opacity>0
    readonly property var stageRecord:scenePreview&&scenePreview.id===stageLayer?.id?scenePreview.value:stageLayer?.id===guideLayer?.id?(pending??actual):stageLayer?.perspective3d
    readonly property var geometry:Perspective.geometry(pending??actual,stageRecord,documentWidth,documentHeight)
    visible:!!guideLayer&&Folders.visible(board,guideLayer)&&opacity>0&&!!geometry
    opacity:((guideLayer?.opacity??0)/100)*(Folders.ancestors(board,guideLayer)??[]).reduce((a,f)=>a*f.opacity/100,1)
    Canvas {
        id:wire;objectName:"soulPerspectiveLayerWire_"+root.guideLayer?.id
        anchors.fill:parent;enabled:false;renderTarget:Canvas.Image
        Connections{target:root;function onGeometryChanged(){wire.requestPaint()}function onZoomChanged(){wire.requestPaint()}function onOffsetXChanged(){wire.requestPaint()}function onOffsetYChanged(){wire.requestPaint()}function onShowAxesChanged(){wire.requestPaint()}function onSnapTargetHoverChanged(){wire.requestPaint()}function onSelectedChanged(){wire.requestPaint()}function onStageVisibleChanged(){wire.requestPaint()}}
        Component.onCompleted:requestPaint();onAvailableChanged:if(available)requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
        onPaint:{
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);const g=root.geometry;if(!g)return;
            function paths(segments,color,weight){c.strokeStyle=color;c.lineWidth=weight;c.beginPath();for(const s of segments){c.moveTo(s[0][0]*root.zoom-root.offsetX,s[0][1]*root.zoom-root.offsetY);c.lineTo(s[1][0]*root.zoom-root.offsetX,s[1][1]*root.zoom-root.offsetY);}c.stroke();}
            paths(g.ground,root.snapTargetHover?Colors.orange:Qt.rgba(Colors.cyan.r,Colors.cyan.g,Colors.cyan.b,.27),1);
            if(g.horizon)paths([g.horizon],Qt.rgba(Colors.cyan.r,Colors.cyan.g,Colors.cyan.b,.42),1);
            if(root.stageVisible&&g.contact.length>=3){c.fillStyle="rgba(130,130,130,0.32)";c.beginPath();for(let i=0;i<g.contact.length;i++){const p=g.contact[i];if(!i)c.moveTo(p[0]*root.zoom-root.offsetX,p[1]*root.zoom-root.offsetY);else c.lineTo(p[0]*root.zoom-root.offsetX,p[1]*root.zoom-root.offsetY);}c.closePath();c.fill();}
            paths(g.edges,root.snapTargetHover?Colors.orange:Colors.omnitrix,1.5);
            if(root.showAxes&&root.selected||root.snapTargetHover){const colors=[Colors.red,Colors.green,Colors.blue];for(let i=0;i<g.axes.length;i++){const a=g.axes[i];paths([a.segment],colors[["X","Y","Z"].indexOf(a.label)],2);const p=a.segment[1];c.fillStyle=colors[["X","Y","Z"].indexOf(a.label)];c.font="12px sans-serif";c.fillText(a.label,p[0]*root.zoom-root.offsetX+3,p[1]*root.zoom-root.offsetY-3);}}

        }
    }
    Item {
        id:box;objectName:"soulPerspectiveLayerBounds_"+root.guideLayer?.id
        visible:root.operation&&root.selected&&!!root.geometry
        x:(root.geometry?.bounds[0]??0)*root.zoom-root.offsetX;y:(root.geometry?.bounds[1]??0)*root.zoom-root.offsetY
        width:Math.max(1,((root.geometry?.bounds[2]??0)-(root.geometry?.bounds[0]??0))*root.zoom)
        height:Math.max(1,((root.geometry?.bounds[3]??0)-(root.geometry?.bounds[1]??0))*root.zoom)
        Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.white;enabled:false}
        MouseArea {
            id:body;objectName:"soulPerspectiveLayerMove_"+root.guideLayer?.id;anchors.fill:parent;enabled:root.editable;acceptedButtons:Qt.LeftButton|Qt.RightButton;preventStealing:true;cursorShape:dragKind==="vertical"?Qt.SizeVerCursor:Qt.SizeAllCursor
            property point start
            property var original:null
            property string dragKind:"move"
            onPressed:m=>{if(m.button===Qt.RightButton&&root.actual?.role==="stage"){m.accepted=false;return;}dragKind=m.button===Qt.RightButton?"vertical":"move";original=root.doc.copy(root.actual);start=mapToItem(root,m.x,m.y);root.pending=original;}
            onPositionChanged:m=>{if(!original)return;const p=mapToItem(root,m.x,m.y);root.pending=Perspective.drag(original,original.role==="stage"?original:root.stageRecord,root.documentWidth,root.documentHeight,(p.x-start.x)/root.zoom,(p.y-start.y)/root.zoom,dragKind);}
            onReleased:m=>{
                const owner=root.doc,bid=root.board.id,lid=root.guideLayer?.id,from=original,to=root.pending,p=mapToItem(root,m.x,m.y),isClick=dragKind==="move"&&Math.hypot(p.x-start.x,p.y-start.y)<3;
                original=null;root.pending=null;dragKind="move";
                if(isClick){root.pickRequested(Qt.point((p.x+root.offsetX)/root.zoom,(p.y+root.offsetY)/root.zoom));return;}
                if(from&&to)owner.setPerspectiveLayer(bid,lid,from,to);
            }
            onCanceled:{original=null;root.pending=null;dragKind="move";}
        }
        Repeater {
            model:[{id:"lt",x:0,y:0},{id:"t",x:.5,y:0},{id:"rt",x:1,y:0},{id:"l",x:0,y:.5},{id:"r",x:1,y:.5},{id:"lb",x:0,y:1},{id:"b",x:.5,y:1},{id:"rb",x:1,y:1}]
            Rectangle{
                required property var modelData
                objectName:"soulPerspectiveLayerHandle_"+modelData.id+"_"+root.guideLayer?.id
                width:9;height:9;x:box.width*modelData.x-width/2;y:box.height*modelData.y-height/2
                color:Colors.dark;border.color:Colors.white;border.width:1;opacity:root.editable?1:.42
                MouseArea{
                    anchors.fill:parent;anchors.margins:-3;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true
                    cursorShape:parent.modelData.x===.5?Qt.SizeVerCursor:parent.modelData.y===.5?Qt.SizeHorCursor:parent.modelData.x===parent.modelData.y?Qt.SizeFDiagCursor:Qt.SizeBDiagCursor
                    property point start;property var original:null
                    onPressed:m=>{original=root.doc.copy(root.actual);start=mapToItem(root,m.x,m.y);root.pending=original;}
                    onPositionChanged:m=>{if(!original)return;const p=mapToItem(root,m.x,m.y);root.pending=Perspective.drag(original,original.role==="stage"?original:root.stageRecord,root.documentWidth,root.documentHeight,(p.x-start.x)/root.zoom,(p.y-start.y)/root.zoom,parent.modelData.id);}
                    onReleased:{const owner=root.doc,bid=root.board.id,lid=root.guideLayer?.id,from=original,to=root.pending;original=null;root.pending=null;if(from&&to)owner.setPerspectiveLayer(bid,lid,from,to);}
                    onCanceled:{original=null;root.pending=null;}
                }
            }
        }
    }
}
