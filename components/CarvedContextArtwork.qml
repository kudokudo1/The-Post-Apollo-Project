import QtQuick
import "PrismArtwork.js" as Prism
import "CubeHardwareLineArtwork.js" as Cube

// Passive physical contextual glyph, never the input owner. Exact original
// line geometry, separate luminous pigment and Eject-style incision walls.
// Hover changes only inner line and glow ink; selected holds its magenta.
// Housing seam and cap remain wholly owned by the existing button.
// Press retains the halo and the recess/lip, never a bright filled core.
Item {
    id: art
    objectName:"carvedContextArtwork"
    required property string kind
    required property var material
    property bool hovered:false
    property bool pressed:false
    property bool selected:false
    property bool lit:true
    readonly property string coreState:!lit||pressed?"cut":selected?"open":hovered?"hover":"idle"
    readonly property string glowState:selected?"open":pressed||hovered?"hover":"idle"
    readonly property real glowStrength:!lit?0:selected?VisualLanguage.actionContentSelectedOpacity:
        pressed?VisualLanguage.actionContentPressedOpacity:
        hovered?VisualLanguage.actionContentHoverOpacity:VisualLanguage.actionContentIdleOpacity
    readonly property var basePalette:[Colors.white,Colors.orange,Colors.yellow,
        Colors.green,Colors.cyan,Colors.blue,Colors.purple,Colors.magenta,Colors.black]
    function rgba(c){return [c.r,c.g,c.b]}
    function solid(c){return basePalette.map(()=>rgba(c))}
    readonly property var corePalette:coreState==="cut"?solid(material.recess):
        coreState==="open"?solid(Colors.magenta):coreState==="hover"?solid(Colors.orange):basePalette.map(rgba)
    readonly property var glowPalette:glowState==="open"?solid(Colors.magenta):glowState==="hover"?solid(Colors.orange):basePalette.map(rgba)
    enabled:false
    Accessible.ignored:true
    function draw(ctx,palette,multiplier) {
        if(kind==="prism")Prism.paintHardwareLine(ctx,width,height,palette,multiplier)
        else if(kind==="cube")Cube.paint(ctx,width,height,palette,multiplier)
    }
    // Original cube-v14a glow vector's three stroke widths/alpha. The
    // Prism compact path needs the same logical optical spread, not a wider
    // full-cap wash. Existing action opacity tokens supply the three detents.
    Canvas {
        id:halo;objectName:"carvedContextGlow"
        anchors.fill:parent;opacity:art.glowStrength
        renderTarget:Canvas.Image;renderStrategy:Canvas.Immediate
        readonly property var inks:art.glowPalette
        onInksChanged:requestPaint()
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        Component.onCompleted:requestPaint()
        onPaint:{
            const ctx=getContext("2d");if(!ctx)return;
            ctx.reset();if(width<=0||height<=0)return;
            const passes=[[8/1.65,.10],[5/1.65,.19],[3/1.65,.32]];
            const scale=art.kind==="prism"?.55:1;
            for(const pass of passes){ctx.save();ctx.globalAlpha=pass[1];art.draw(ctx,inks,Math.max(1,pass[0]*scale));ctx.restore();}
        }
    }
    Canvas {
        id:core;objectName:"carvedContextCore"
        anchors.fill:parent;renderTarget:Canvas.Image;renderStrategy:Canvas.Immediate
        readonly property var inks:art.corePalette
        readonly property var physicalMaterial:art.material
        onInksChanged:requestPaint()
        onPhysicalMaterialChanged:requestPaint()
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        Component.onCompleted:requestPaint()
        onPaint:{
            const ctx=getContext("2d");if(!ctx)return;
            ctx.reset();if(width<=0||height<=0||!physicalMaterial)return;
            // Same offsets and depth as MediaTransportGlyph/Eject.
            ctx.save();ctx.translate(-.55,-.80);art.draw(ctx,art.solid(physicalMaterial.recess),1);ctx.restore();
            ctx.save();ctx.translate(.55,1.45);ctx.globalAlpha=.45;art.draw(ctx,art.solid(physicalMaterial.highlight),1);ctx.restore();
            art.draw(ctx,inks,1);
        }
    }
}
