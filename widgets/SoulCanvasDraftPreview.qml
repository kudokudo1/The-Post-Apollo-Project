import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide

// Exact draft aspect, paper ink, the same local guide painter and one seed.
// This is not an artboard and never writes the document or requests location.
Item{
    id:root
    objectName:"soulNewCanvasPreview"
    required property int pixelWidth
    required property int pixelHeight
    required property int seed
    required property bool paperEnabled
    required property color paperColor
    required property int coverage
    property var guide:null
    property bool guidePending:false
    property bool samplingAllowed:true
    readonly property int square:Math.max(0,Math.floor(width))
    implicitHeight:16+square+26
    readonly property real fitScale:Math.max(0,square-8)/Math.max(1,pixelWidth,pixelHeight)
    GohuText{
        id:title;objectName:"soulNewCanvasPreviewHeading";width:parent.width;height:16;text:"PREVIEW";color:Colors.white;font.pixelSize:11
        PrismTextGlow{labelItem:title;solidColorEnabled:true;solidColor:Colors.white;strength:.65;z:-1}
    }
    Rectangle{
        id:frame;objectName:"soulNewCanvasPreviewSquare"
        y:title.height;width:root.square;height:width;color:Colors.black;border.width:1;border.color:Colors.rose;clip:true
        Item{
            id:sheet;objectName:"soulNewCanvasPreviewSheet"
            anchors.centerIn:parent;width:Math.max(0,Math.min(frame.width-8,root.pixelWidth*root.fitScale));height:Math.max(0,Math.min(frame.height-8,root.pixelHeight*root.fitScale))
            clip:true
            Rectangle{objectName:"soulNewCanvasPreviewPaper";anchors.fill:parent;color:root.paperColor;visible:root.paperEnabled}
            Rectangle{
                anchors.fill:parent;visible:!root.paperEnabled&&(root.guide===false||root.guidePending);color:Colors.dark
                GohuText{anchors.fill:parent;anchors.margins:3;text:root.guidePending?"UPDATING":"UNAVAILABLE";color:Colors.white;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
            }
            Canvas{
                objectName:"soulNewCanvasPreviewGuide"
                anchors.fill:parent;visible:!root.paperEnabled&&root.guide!==false&&!root.guidePending
                readonly property int seed:root.seed
                readonly property int guideCoverage:root.coverage
                readonly property var mode:root.guide===false?null:root.guide
                readonly property var stars:astro.receiptKey===astro.key?astro.stars:[]
                readonly property var bodies:astro.receiptKey===astro.key?astro.bodies:[]
                readonly property real fit:root.fitScale
                renderTarget:Canvas.Image
                onWidthChanged:requestPaint();onHeightChanged:requestPaint();onSeedChanged:requestPaint();onGuideCoverageChanged:requestPaint();onModeChanged:requestPaint();onStarsChanged:requestPaint();onBodiesChanged:requestPaint();onFitChanged:requestPaint()
                onPaint:if(fit>0)Guide.paint(getContext("2d"),width,height,fit,seed,mode,stars,0,0,width,height,14,guideCoverage,false,bodies)
            }
        }
    }
    SoulSkyGuideReader{
        id:astro
        objectName:"soulNewCanvasPreviewAstro"
        guide:root.guide&&root.guide!==false&&["fixed","live"].includes(root.guide.mode)?root.guide:null
        sampling:root.visible&&root.samplingAllowed&&!root.paperEnabled&&!!guide&&!root.guidePending
    }
    GohuText{
        id:readout;objectName:"soulNewCanvasPreviewReadout"
        anchors.top:frame.bottom;width:parent.width;height:12;text:root.pixelWidth+" × "+root.pixelHeight+" px";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
        PrismTextGlow{labelItem:readout;solidColorEnabled:true;solidColor:Colors.white;strength:.55;z:-1}
    }
    GohuText{
        objectName:"soulNewCanvasPreviewStatus";anchors.top:readout.bottom;width:parent.width;height:14;font.pixelSize:9;elide:Text.ElideRight
        text:root.paperEnabled?"PAPER":root.guidePending?"UPDATING GUIDE":root.guide===false?"OBSERVER UNAVAILABLE":astro.guide?(astro.receiptKey===astro.key&&astro.receiptKey?"ASTROTERM • "+astro.sampledUtc+" UTC":astro.notice||"ASTROTERM PENDING"):root.guide?.mode==="checker"?"CHECKERBOARD GUIDE":"RANDOM GUIDE"
        color:root.guide===false?Colors.yellow:Colors.cyan
    }
}
