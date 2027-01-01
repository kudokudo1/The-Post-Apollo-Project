import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
import "SoulBrushDabPolicy.js" as Brush
import "SoulLogicalStrokePolicy.js" as Logical
import "SoulStrokeStabilizer.js" as Stabilizer
import "SoulStampBrushPolicy.js" as Stamp
import "SoulPixelBrushPolicy.js" as Pixel

// Bounded, read-only brush proof. The two canvases use the SAME mark renderer
// as artwork, not a decorative brush icon; no edit owner or extra sky reader.
Item{
    id:root
    objectName:"soulPane8BrushPreview"
    required property var draft
    property var viewport:null
    readonly property var doc:viewport?.doc??null
    readonly property var board:doc?.selectedBoard??null
    readonly property var activeLayer:doc?.selectedLayer(board)??null
    readonly property string key:draft.activeStrokeKey
    readonly property string tool:({"pixel":"pixel","1:0":"pen","1:1":"pencil","1:2":"brush","1:3":"eraser","1:4":"spray","1:5":"stamp"})[key]??""
    readonly property var stroke:draft.activeStroke
    readonly property string color:draft.colorDraft.selectedHex
    readonly property bool erase:tool==="eraser"||draft.colorDraft.selectedAlpha===0
    readonly property var brush:draft.brushSettings()
    readonly property var stamp:draft.stampSettings()
    readonly property bool aa:draft.antiAliasAvailable(key,activeLayer)?draft.antiAliasFor(key):true
    readonly property bool gridEraser:tool==="eraser"&&(doc?.rasterLayer(activeLayer)??false)&&!doc?.maskEditing
    readonly property bool softEdge:draft.softEdgeAvailable(key,activeLayer)?draft.softEdgeFor(key):tool==="brush"
    readonly property int stabilizer:draft.stabilizerAvailable(key)?draft.stabilizerFor(key):0
    readonly property real diameter:Math.max(0,Math.min(1000,stroke?.thickness??0))
    readonly property real paddingFactor:tool==="pixel"&&softEdge?(diameter+2)/Math.max(1,diameter):tool==="stamp"?1+stamp.scatter/100:tool==="pen"&&!aa?Math.SQRT2:tool==="spray"?1.12:1
    readonly property real fit:Math.max(.001,Math.min(1,(leftInk.width-4)/Math.max(1,diameter*paddingFactor),(rightInk.height-4)/Math.max(1,diameter*paddingFactor),(rightInk.width-4)/Math.max(1,diameter*paddingFactor*1.7)))
    readonly property bool supported:!!tool&&diameter>0&&(stroke?.opacity??0)>0&&(tool!=="brush"||brush.density>0)
    function mark(points){
        if(!supported)return null;
        const m={kind:"stroke",tool:tool,color:color.toLowerCase(),width:diameter,opacity:stroke.opacity,points:points};
        if(tool==="brush"&&!Brush.legacy(brush))m.brush=Object.assign({},brush)
        if(tool==="brush"&&!softEdge)m.softEdge=false
        if(["pen","pencil","eraser","pixel"].includes(tool)&&softEdge)m.softEdge=true
        if(stabilizer>0&&Stabilizer.supported(tool)){
            m.stabilizer=stabilizer;let filtered=[points[0]];for(let i=1;i<points.length;i++)filtered=Stabilizer.advance(filtered,points[i],stabilizer,diameter);m.points=filtered;
        }
        if((m.brush||m.softEdge===false)&&!Brush.admit(m.points,diameter))return null;
        if(tool==="stamp"){m.stamp=Object.assign({},stamp,{seed:21404,inkAlpha:erase?255:stamp.inkAlpha});if(!Stamp.admit(m.points,diameter,m.stamp))return null;}
        if(gridEraser){m.gridEraser=true;if(m.softEdge===true&&!Logical.admit(m.points,diameter,"round"))return null;}
        if(tool==="pixel"&&Pixel.count(m.points)>(m.softEdge===true?Pixel.MAX_SOFT_CELLS:Pixel.MAX_CELLS))return null;
        if(!aa&&tool!=="pixel"&&!gridEraser){
            if(!["spray","stamp"].includes(tool)&&!Logical.admit(m.points,diameter,tool==="pen"?"square":"round"))return null;
            m.antialias=false;
        }
        if(erase&&tool!=="eraser")m.erase=true;
        return m;
    }
    function path(w,h,sample){
        const pad=Math.min(w*.32,diameter*fit*paddingFactor/2+2)
        if(!sample)return [[Math.floor(w/2/fit),Math.floor(h/2/fit)]];
        const span=Math.max(0,w-pad*2),amp=Math.max(0,(h-diameter*fit*paddingFactor-6)*.28);
        const points=[];
        for(let i=0;i<=12;i++){
            const t=i/12,x=(pad+span*t)/fit,y=(h/2+amp*Math.sin(t*Math.PI*2))/fit;
            points.push(tool==="pixel"?[Math.floor(x),Math.floor(y)]:[Math.round(x*100)/100,Math.round(y*100)/100]);
        }
        return points;
    }
    function marks(w,h,sample){
        if(w<4||h<4||!supported)return [];
        let pts=path(w,h,sample),m=mark(pts);
        // Very large authored brushes are shown at fit scale, with an
        // example short enough to meet the real engine's work limit.
        for(let i=0;!m&&sample&&i<7;i++){
            const cx=w/2/fit,cy=h/2/fit;
            pts=pts.map(p=>tool==="pixel"?[Math.round(cx+(p[0]-cx)*.67),Math.round(cy+(p[1]-cy)*.67)]:[cx+(p[0]-cx)*.67,cy+(p[1]-cy)*.67]);m=mark(pts);
        }
        if(!m)return [];
        // Real erase operation against a small isolated pigment field. The
        // transparent holes reveal the left solid well/right guide, never art.
        if(erase){
            const rows=[];const bw=Math.ceil(w/fit),bh=Math.ceil(h/fit);
            // Use a broad single line instead of a huge logical raster allocation.
            const backing={kind:"stroke",tool:"pen",color:"#dd96ff",width:bh*2,opacity:100,points:[[0,bh/2],[bw,bh/2]]};
            return [backing,m];
        }
        return [m];
    }
    clip:true
    readonly property real boxHeight:Math.max(0,Math.min(1000,height-4))
    readonly property real usableWidth:Math.max(0,Math.min(1000,width-6))
    // Both preview wells belong to the same translucent backing depth as
    // P3 Wheel/P6 list. Publish exact separate holes; the 2px gap stays solid.
    readonly property var backdropHoles:[leftBox,rightBox].filter(b=>b.visible&&b.width>0&&b.height>0).map(b=>({
        x:previewRow.x+b.x,y:previewRow.y+b.y,width:b.width,height:b.height,ellipse:false
    }))
    Row{
        id:previewRow
        anchors.centerIn:parent;spacing:2
        SoulWorkspaceRecess{
            id:leftBox;objectName:"soulBrushPreviewDabBox"
            width:Math.floor(root.usableWidth*.34);height:root.boxHeight;clip:true
            // Preserve dark-ink contrast without making a solid opaque box.
            recessInk:Qt.colorEqual(root.color,Colors.black)?"#cecad7":Colors.black
            SoulArtworkPaintCanvas{
                id:leftInk;objectName:"soulBrushPreviewDabInk";anchors.fill:parent;anchors.margins:1
                scale:root.fit;marks:root.marks(width,height,false)
                layer.enabled:visible&&!!root.viewport?.paletteProof?.displayTexture
                layer.effect:SoulColorProofEffect{lut:root.viewport?.paletteProof?.displayTexture??null}
            }
            Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.rose}
        }
        SoulWorkspaceRecess{
            id:rightBox;objectName:"soulBrushPreviewStrokeBox"
            width:root.usableWidth-leftBox.width;height:root.boxHeight;clip:true
            Canvas{
                id:guide;objectName:"soulBrushPreviewGuide";anchors.fill:parent;anchors.margins:1
                // Guide artwork is only a preview backdrop. Keep its exact
                // spatial receipt/density but subdue it behind the full ink.
                opacity:.30
                renderTarget:Canvas.Image
                readonly property var mode:root.board?.skyGuide??null
                readonly property int seed:root.board?.skySeed??1
                readonly property int coverage:Guide.coverage(root.board?.guideOpacity)
                readonly property var stars:root.viewport?.guideReceiptKey===root.viewport?.guideCurrentKey?root.viewport?.guideStars??[]:[]
                readonly property var bodies:root.viewport?.guideBodies??[]
                readonly property var iss:root.viewport?.guideIss??null
                onModeChanged:requestPaint();onSeedChanged:requestPaint();onCoverageChanged:requestPaint()
                onStarsChanged:requestPaint();onBodiesChanged:requestPaint();onIssChanged:requestPaint()
                onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                onPaint:Guide.paint(getContext("2d"),width,height,.45,seed,mode,stars,0,0,width,height,6,coverage,false,bodies,iss)
            }
            SoulArtworkPaintCanvas{
                id:rightInk;objectName:"soulBrushPreviewStrokeInk";anchors.fill:parent;anchors.margins:1
                scale:root.fit;marks:root.marks(width,height,true)
                layer.enabled:visible&&!!root.viewport?.paletteProof?.displayTexture
                layer.effect:SoulColorProofEffect{lut:root.viewport?.paletteProof?.displayTexture??null}
            }
            Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.rose}
            GohuText{anchors.centerIn:parent;width:parent.width-4;visible:!root.supported&&parent.height>=16;text:"NO BRUSH";color:Colors.white;font.pixelSize:8;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
        }
    }
}
