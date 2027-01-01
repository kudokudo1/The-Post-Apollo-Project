import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
import "SoulViewGeometry.js" as ViewGeometry

// Read-only navigator projection of the same active board and camera owner.
// No thumbnail capture, second camera, document allocation or navigation writes.
Item{
    id:root
    objectName:"soulPane5Navigator"
    required property var viewport
    readonly property var doc:viewport?.doc??null
    readonly property var board:doc?.selectedBoard??null
    // Existing square records remain exactly supported; rectangular records
    // use their separately authored dimensions as the owner adopts them.
    readonly property real boardW:board?(board.width??board.size):0
    readonly property real boardH:board?(board.height??board.size):0
    readonly property bool validBoard:!!board&&boardW>0&&boardH>0
    readonly property bool rotated:!!viewport&&viewport.viewRotation!==0
    readonly property var logicalCorners:viewport?[
        viewport.logicalAt(0,0),viewport.logicalAt(viewport.width,0),
        viewport.logicalAt(viewport.width,viewport.height),viewport.logicalAt(0,viewport.height)]:[]
    readonly property real logicalLeft:logicalCorners.length?Math.min(...logicalCorners.map(p=>p.x)):0
    readonly property real logicalTop:logicalCorners.length?Math.min(...logicalCorners.map(p=>p.y)):0
    readonly property real logicalRight:logicalCorners.length?Math.max(...logicalCorners.map(p=>p.x)):0
    readonly property real logicalBottom:logicalCorners.length?Math.max(...logicalCorners.map(p=>p.y)):0
    function clamp(v){return Math.max(0,Math.min(1,v));}
    readonly property var visiblePolygon:validBoard?ViewGeometry.clipPolygon(logicalCorners.map(p=>({x:(p.x-board.x)/boardW,y:(p.y-board.y)/boardH}))):[]
    readonly property real normLeft:visiblePolygon.length?Math.min(...visiblePolygon.map(p=>p.x)):0
    readonly property real normTop:visiblePolygon.length?Math.min(...visiblePolygon.map(p=>p.y)):0
    readonly property real normRight:visiblePolygon.length?Math.max(...visiblePolygon.map(p=>p.x)):0
    readonly property real normBottom:visiblePolygon.length?Math.max(...visiblePolygon.map(p=>p.y)):0
    readonly property real visibleFraction:ViewGeometry.polygonArea(visiblePolygon)
    readonly property bool intersects:validBoard&&visibleFraction>1e-12
    readonly property bool fullyVisible:intersects&&visibleFraction>1-1e-9
    readonly property int viewPercentX:validBoard?Math.round(clamp(((logicalLeft+logicalRight)/2-board.x)/boardW)*100):0
    readonly property int viewPercentY:validBoard?Math.round(clamp(((logicalTop+logicalBottom)/2-board.y)/boardH)*100):0
    clip:true
    Item{
        id:mapArea
        objectName:"soulPane5NavigatorMap"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:readout.top;anchors.margins:2
        visible:root.validBoard&&width>0&&height>0
        Rectangle{
            id:mini
            objectName:"soulPane5NavigatorBoard"
            anchors.centerIn:parent
            readonly property real fitScale:root.validBoard?Math.max(0,Math.min(parent.width/root.boardW,parent.height/root.boardH)):0
            width:root.boardW*fitScale;height:root.boardH*fitScale
            color:"transparent";clip:true
            border.width:root.fullyVisible?0:1;border.color:Qt.rgba(1,1,1,.32)
            Canvas{
                id:miniGuide;objectName:"soulNavigatorGuide";anchors.fill:parent
                visible:!root.board?.metadata?.paperColor
                readonly property int guideCoverage:Guide.coverage(root.board?.guideOpacity)
                onGuideCoverageChanged:requestPaint()
                readonly property var mode:root.board?.skyGuide??null
                readonly property int seed:root.board?.skySeed??0
                readonly property var stars:root.viewport?.guideStars??[]
                readonly property var bodies:root.viewport?.guideBodies??[]
                readonly property var iss:root.viewport?.guideIss??null
                onIssChanged:requestPaint()
                readonly property real scale:mini.fitScale
                onModeChanged:requestPaint()
                onSeedChanged:requestPaint()
                onStarsChanged:requestPaint();onBodiesChanged:requestPaint()
                onScaleChanged:requestPaint()
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                renderTarget:Canvas.Image
                onPaint:if(scale>0)Guide.paint(getContext("2d"),width,height,scale,seed,mode,stars,0,0,width,height,14,guideCoverage,false,bodies,iss)
            }
            Item{
                objectName:"soulNavigatorProfileSurface";anchors.fill:parent
                layer.enabled:visible&&!!root.viewport?.paletteProof?.displayTexture
                layer.effect:SoulColorProofEffect{lut:root.viewport?.paletteProof?.displayTexture??null}
                Rectangle{objectName:"soulNavigatorPaper";anchors.fill:parent;visible:!!root.board?.metadata?.paperColor;color:root.board?.metadata?.paperColor??"transparent"}
                SoulArtboardLayerContent{
                    objectName:"soulNavigatorLayerContent";anchors.fill:parent;board:root.board
                    layers:root.doc?.layerList(root.board)??[];zoom:mini.fitScale;sourceLimit:256;objectPrefix:"soulNavigator";pendingStroke:root.doc?.pendingStroke??null;queuedStrokes:root.doc?.tabletStrokePreviews??[];pendingGradient:root.doc?.pendingGradient??null
                }
            }
            Item{
                id:visibleArea
                objectName:"soulPane5NavigatorVisible"
                x:root.normLeft*mini.width;y:root.normTop*mini.height
                width:Math.max(0,(root.normRight-root.normLeft)*mini.width);height:Math.max(0,(root.normBottom-root.normTop)*mini.height)
                visible:root.intersects
                PrismBorderGlow{anchors.fill:parent;visible:!root.rotated;flameMode:true;compact:true;strength:1.1}
                Canvas{
                    objectName:"soulNavigatorRotatedPolygon";anchors.fill:parent;visible:root.rotated&&root.intersects
                    property var points:root.visiblePolygon
                    onPointsChanged:requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
                    onPaint:{
                        const ctx=getContext("2d");ctx.clearRect(0,0,width,height);
                        if(!visible||points.length<3)return;
                        ctx.beginPath();for(let i=0;i<points.length;i++){const p=points[i],x=(p.x-root.normLeft)*mini.width,y=(p.y-root.normTop)*mini.height;if(i===0)ctx.moveTo(x,y);else ctx.lineTo(x,y);}
                        ctx.closePath();ctx.strokeStyle=Colors.magenta;ctx.lineWidth=2;ctx.stroke();ctx.strokeStyle=Colors.white;ctx.lineWidth=.7;ctx.stroke();
                    }
                }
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
