import QtQuick
import "SoulTransparencyPaint.js" as Guide

// Viewport-only background. Own bounded paint surface behind artwork, with
// the active artboard aperture explicitly cleared. No document/export owner.
Item{
    id:root
    objectName:"soulWorkspaceSky"
    required property var backgroundSpec
    required property var camera
    required property real renderLeft
    required property real renderTop
    required property real documentWidth
    required property real documentHeight
    required property var board
    required property real boardWidth
    required property real boardHeight
    property bool issEnabled:false
    property int issRetrySerial:0
    readonly property bool astronomical:["fixed","live"].includes(backgroundSpec.mode)
    readonly property var reader:astroLoader.item
    readonly property string notice:astronomical?("WORKSPACE SKY // "+(reader?.notice||"WAITING FOR ASTROTERM")):""
    readonly property string issNotice:astronomical&&issEnabled?reader?.issNotice??"":""
    Loader{
        id:astroLoader;active:root.visible&&root.astronomical
        sourceComponent:SoulSkyGuideReader{objectName:"soulWorkspaceAstroReader";guide:root.backgroundSpec;sampling:root.visible&&root.astronomical;issEnabled:root.issEnabled;issRetrySerial:root.issRetrySerial}
    }
    Canvas{
        id:sky;objectName:"soulWorkspaceSkyPaint";anchors.fill:parent;enabled:false;renderTarget:Canvas.Image
        readonly property var frame:root.camera
        readonly property string mode:root.backgroundSpec.mode
        readonly property var receipt:root.reader&&root.reader.receiptKey===root.reader.key?root.reader.stars:[]
        readonly property var bodies:root.reader&&root.reader.receiptKey===root.reader.key?root.reader.bodies:[]
        readonly property var iss:root.reader?.issReceipt??null
        onIssChanged:requestPaint()
        readonly property real holeX:root.board?frame.ox+root.board.x*frame.zoom-frame.x-root.renderLeft:0
        readonly property real holeY:root.board?frame.oy+root.board.y*frame.zoom-frame.y-root.renderTop:0
        readonly property real holeW:root.boardWidth*frame.zoom
        readonly property real holeH:root.boardHeight*frame.zoom
        onFrameChanged:if(visible)requestPaint()
        onModeChanged:requestPaint()
        onReceiptChanged:requestPaint();onBodiesChanged:requestPaint()
        onHoleXChanged:requestPaint();onHoleYChanged:requestPaint();onHoleWChanged:requestPaint();onHoleHChanged:requestPaint()
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onAvailableChanged:if(available)requestPaint()
        onVisibleChanged:if(visible)requestPaint()
        onPaint:{
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
            if(!visible||width<=0||height<=0)return;
            if(root.astronomical){
                // One real celestial display field mapped to the viewport
                // without stretching or tiling its sky positions. Rotates
                // with the view, but is a far-field backdrop when panning.
                Guide.paint(c,width,height,1,21404,root.backgroundSpec,receipt,0,0,width,height,22,40,false,bodies,iss);
            }else{
                // Procedural stars stay registered to the logical world
                // under pan and zoom, like the original workspace grid.
                Guide.paint(c,width,height,frame.zoom,21404,null,[],frame.x+root.renderLeft-frame.ox,frame.y+root.renderTop-frame.oy,root.documentWidth*frame.zoom,root.documentHeight*frame.zoom,22,40);
            }
            if(holeW>0&&holeH>0)c.clearRect(holeX,holeY,holeW,holeH);
        }
    }
}
