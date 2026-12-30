import QtQuick
import "../components"
import "SoulSelectionMesh.js" as Mesh

Item {
    id:root
    required property var doc
    required property real zoom
    required property real panX
    required property real panY
    readonly property var nodes:visible?doc.transformDraft?.nodes??[]:[]
    readonly property var edges:visible&&doc.transformDraft?.mesh?Mesh.meshEdges(doc.transformDraft.mesh.triangles):[]
    function px(i){return nodes[i][0]*zoom-panX;}
    function py(i){return nodes[i][1]*zoom-panY;}
    Canvas{
        id:grid;anchors.fill:parent;renderTarget:Canvas.Image
        onPaint:{
            const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
            if(!root.nodes.length)return;
            ctx.lineWidth=1;ctx.strokeStyle=Colors.yellow;ctx.beginPath();
            for(const e of root.edges){ctx.moveTo(root.px(e[0]),root.py(e[0]));ctx.lineTo(root.px(e[1]),root.py(e[1]));}
            ctx.stroke();
        }
    }
    onNodesChanged:grid.requestPaint()
    onEdgesChanged:grid.requestPaint()
    onZoomChanged:grid.requestPaint()
    onPanXChanged:grid.requestPaint()
    onPanYChanged:grid.requestPaint()
    onWidthChanged:grid.requestPaint()
    onHeightChanged:grid.requestPaint()
    Repeater{
        model:root.nodes.length
        Item{
            id:point;required property int index;objectName:"soulMeshNode_"+index
            width:18;height:18;x:root.px(index)-width/2;y:root.py(index)-height/2
            Rectangle{anchors.centerIn:parent;width:8;height:8;color:drag.containsMouse||drag.pressed?Colors.yellow:Colors.black;border.color:Colors.yellow;border.width:1}
            MouseArea{
                id:drag;anchors.fill:parent;hoverEnabled:true;preventStealing:true;acceptedButtons:Qt.LeftButton;cursorShape:Qt.SizeAllCursor
                function place(x,y){const q=mapToItem(root,x,y);root.doc.updateMeshNode(point.index,(q.x+root.panX)/root.zoom,(q.y+root.panY)/root.zoom);}
                onPositionChanged:mouse=>{if(pressed)place(mouse.x,mouse.y);}
                onReleased:mouse=>place(mouse.x,mouse.y)
            }
        }
    }
}
