import QtQuick
import "../components"

// Read-only navigator projection of the same active board and camera owner.
// No thumbnail capture, second camera, document allocation or navigation writes.
Item{
    id:root
    objectName:"soulPane5Navigator"
    required property var viewport
    readonly property var doc:viewport?.doc??null
    readonly property var board:doc?.selectedBoard??null
    readonly property real logicalLeft:viewport?viewport.logicalAt(0,0).x:0
    readonly property real logicalTop:viewport?viewport.logicalAt(0,0).y:0
    readonly property real logicalRight:viewport?viewport.logicalAt(viewport.width,viewport.height).x:0
    readonly property real logicalBottom:viewport?viewport.logicalAt(viewport.width,viewport.height).y:0
    function clamp(v){return Math.max(0,Math.min(1,v));}
    readonly property real normLeft:board?clamp((logicalLeft-board.x)/board.size):0
    readonly property real normTop:board?clamp((logicalTop-board.y)/board.size):0
    readonly property real normRight:board?clamp((logicalRight-board.x)/board.size):0
    readonly property real normBottom:board?clamp((logicalBottom-board.y)/board.size):0
    readonly property bool intersects:!!board&&normRight>normLeft&&normBottom>normTop
    readonly property bool fullyVisible:intersects&&normLeft===0&&normTop===0&&normRight===1&&normBottom===1
    readonly property int viewPercentX:board?Math.round(clamp(((logicalLeft+logicalRight)/2-board.x)/board.size)*100):0
    readonly property int viewPercentY:board?Math.round(clamp(((logicalTop+logicalBottom)/2-board.y)/board.size)*100):0
    clip:true
    Item{
        id:mapArea
        objectName:"soulPane5NavigatorMap"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:readout.top;anchors.margins:2
        visible:!!root.board&&width>0&&height>0
        Rectangle{
            id:mini
            objectName:"soulPane5NavigatorBoard"
            anchors.centerIn:parent;width:Math.max(0,Math.min(parent.width,parent.height));height:width
            color:Colors.dark;clip:true
            border.width:root.fullyVisible?0:1;border.color:Qt.rgba(1,1,1,.32)
            Rectangle{anchors.fill:parent;color:Colors.black;opacity:.35}
            Item{
                id:visibleArea
                objectName:"soulPane5NavigatorVisible"
                x:root.normLeft*mini.width;y:root.normTop*mini.height
                width:Math.max(0,(root.normRight-root.normLeft)*mini.width);height:Math.max(0,(root.normBottom-root.normTop)*mini.height)
                visible:root.intersects
                Rectangle{anchors.fill:parent;color:Colors.white;opacity:.12}
                PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1.1}
            }
        }
    }
    Column{
        id:readout
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        spacing:0
        GohuText{
            objectName:"soulPane5NavigatorZoom"
            width:parent.width;height:12;text:root.doc?(root.doc.zoom*100).toFixed(root.doc.zoom<.01?2:0)+"%":"—"
            color:Colors.white;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight
        }
        GohuText{
            objectName:"soulPane5NavigatorPan"
            width:parent.width;height:11;text:!root.board?"NO PAGE":root.fullyVisible?"FIT":!root.intersects?"OUTSIDE":"X"+root.viewPercentX+" Y"+root.viewPercentY
            color:Colors.yellow;font.pixelSize:8;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight
        }
    }
}
