import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
import "SoulPerspectiveLayerPolicy.js" as Perspective
Item{
    id:root
    required property var board
    required property var layerRecord
    property var stars:[]
    property string prefix:"soulLayerThumbnail"
    readonly property real bw:board?.width??board?.size??0
    readonly property real bh:board?.height??board?.size??0
    readonly property real fit:bw>0&&bh>0?Math.min(width/bw,height/bh):0
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black}
    Item{
        anchors.centerIn:parent;width:root.bw*root.fit;height:root.bh*root.fit;clip:true
        Rectangle{anchors.fill:parent;visible:!!root.board?.metadata?.paperColor;color:root.board?.metadata?.paperColor??"transparent"}
        Canvas{
            id:guide;objectName:root.prefix+"Guide"
            anchors.fill:parent;visible:!root.board?.metadata?.paperColor&&root.fit>0
            readonly property var mode:root.board?.skyGuide??null
            readonly property int seed:root.board?.skySeed??0
            readonly property int coverage:Guide.coverage(root.board?.guideOpacity)
            readonly property var stars:root.stars
            onWidthChanged:requestPaint();onHeightChanged:requestPaint();onModeChanged:requestPaint();onSeedChanged:requestPaint();onCoverageChanged:requestPaint();onStarsChanged:requestPaint()
            onPaint:if(root.fit>0)Guide.paint(getContext("2d"),width,height,root.fit,seed,mode,stars,0,0,width,height,6,coverage)
        }
        Canvas {
            anchors.fill:parent;visible:Perspective.isLayer(root.layerRecord);enabled:false
            readonly property var geometry:visible?Perspective.geometry(root.layerRecord.perspective3d,Perspective.stageFor(root.board.layers??[],root.layerRecord)?.perspective3d,root.bw,root.bh):null
            Component.onCompleted:requestPaint();onAvailableChanged:if(available)requestPaint();onVisibleChanged:if(visible)requestPaint();onGeometryChanged:requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);if(!geometry)return;c.strokeStyle=Colors.omnitrix;c.lineWidth=1;c.beginPath();for(const s of geometry.edges.concat(geometry.ground)){c.moveTo(s[0][0]*root.fit,s[0][1]*root.fit);c.lineTo(s[1][0]*root.fit,s[1][1]*root.fit);}c.stroke();}
        }
        SoulArtboardLayerContent{
            objectPrefix:root.prefix;anchors.fill:parent
            board:root.board;isolatedLayer:true;renderLayerStyles:true;renderLayerFill:true;layers:root.layerRecord?[Object.assign({},root.layerRecord,{visible:true,blendMode:"normal"})]:[]
            zoom:root.fit;sourceLimit:128
        }
    }
    // An adjustment has no source pixels; identify its recipe rather than
    // bake underlying artwork into a misleading isolated thumbnail.
    GohuText{anchors.fill:parent;visible:root.layerRecord?.storageType==="adjustment";text:"FX";font.pixelSize:Math.max(7,Math.min(16,width*.32));color:Colors.yellow;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}
    Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.rose}
}