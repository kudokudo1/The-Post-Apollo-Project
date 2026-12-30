import QtQuick
import "../components"

Item {
    id:root
    required property var doc
    required property real zoom
    required property real panX
    required property real panY
    readonly property var nodes:visible?doc.transformDraft?.nodes??[]:[]
    function px(i){return nodes[i][0]*zoom-panX;}
    function py(i){return nodes[i][1]*zoom-panY;}
    Canvas{
        id:grid;anchors.fill:parent;renderTarget:Canvas.Image
        onPaint:{
            const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
            if(root.nodes.length!==9)return;
            ctx.lineWidth=1;ctx.strokeStyle=Colors.yellow;ctx.beginPath();
            for(let i=0;i<3;i++){ctx.moveTo(root.px(i*3),root.py(i*3));for(let k=1;k<3;k++)ctx.lineTo(root.px(i*3+k),root.py(i*3+k));ctx.moveTo(root.px(i),root.py(i));for(let k=1;k<3;k++)ctx.lineTo(root.px(i+k*3),root.py(i+k*3));}
            ctx.stroke();
        }
    }
    onNodesChanged:grid.requestPaint()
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
