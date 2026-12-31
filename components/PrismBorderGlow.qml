import QtQuick
import "PrismArtwork.js" as Artwork

// Spectral perimeter only. Reuse the Prism button's actual stops and
// orientation: orange bottom-left, cyan at both opposite corners,
// magenta top-right. Draw on the native Canvas vector path, not putImageData.
Item {
    id: halo
    property bool divider: false
    property bool verticalDivider: false // same canonical line, rotated by path rather than an Item transform
    // Soul uses the same perimeter renderer with a distinct optical palette.
    property bool flameMode: false
    // Header controls can reuse precisely the same perimeter falloff with
    // their own semantic colors, without touching existing Prism callers.
    property bool solidMode: false
    property color solidColor: Colors.red
    property bool cubeMode: false
    // Dock-only tighter edge profile; all existing menu callers retain the original.
    property bool compact: false
    // Rear dock profile: stronger exterior falloff within the 10px gutter.
    property bool rearDock: false
    property real strength: 1.0
    property int padding: 12
    readonly property var palette: flameMode ? [Colors.white, Colors.yellow, Colors.orange, Colors.magenta, Colors.rose] : [
        Colors.orange, Colors.yellow, Colors.green, Colors.cyan,
        Colors.blue, Colors.purple, Colors.magenta
    ]
    Canvas {
        id: raster
        anchors.fill: parent
        anchors.margins: -halo.padding
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        contextType: "2d"
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        Component.onCompleted: requestPaint()
        Connections {
            target: halo
            function onStrengthChanged() { raster.requestPaint() }
            function onPaletteChanged() { raster.requestPaint() }
            function onFlameModeChanged() { raster.requestPaint() }
            function onSolidModeChanged() { raster.requestPaint() }
            function onSolidColorChanged() { raster.requestPaint() }
            function onCubeModeChanged() { raster.requestPaint() }
            function onDividerChanged() { raster.requestPaint() }
            function onVerticalDividerChanged() { raster.requestPaint() }
            function onCompactChanged() { raster.requestPaint() }
            function onRearDockChanged() { raster.requestPaint() }
        }
        onPaint: {
            const c=getContext("2d")
            if (!c) return
            c.clearRect(0,0,width,height)
            const p=halo.padding, w=halo.width, h=halo.height
            if (w<=0 || h<=0 || halo.strength<=0) return
            // On rectangular surfaces preserve the same normalized diagonal
            // as the button; a plain corner-to-corner linear gradient would
            // shift the cyan corners on tall/skinny rectangles.
            const norm=1/(w*w)+1/(h*h)
            const g=halo.divider
                ? (halo.verticalDivider ? c.createLinearGradient(0,p,0,p+h) : c.createLinearGradient(p,0,p+w,0))
                : c.createLinearGradient(p,p+h,p+2/w/norm,p+h-2/h/norm)
            const recipe=Artwork.prismGeometry()
            if(halo.solidMode) {
                g.addColorStop(0,halo.solidColor);g.addColorStop(1,halo.solidColor)
            } else if(halo.cubeMode) {
                g.addColorStop(0,Colors.yellow);g.addColorStop(.32,Colors.cyan);
                g.addColorStop(.65,Colors.magenta);g.addColorStop(1,Colors.cyan)
            } else if(halo.flameMode){
                // The horizontal divider follows the flame's ink sequence.
                // Frame edges use their own horizontal/vertical blends below.
                const stops=[0,.08,.30,.49,.70,.87,.94,1], indices=[0,1,1,2,3,4,4,0];
                for(let i=0;i<stops.length;i++)g.addColorStop(stops[i],halo.palette[indices[i]]);
            }else for (let i=0;i<recipe.spectrumStops.length;i++)
                g.addColorStop(recipe.spectrumStops[i],halo.palette[recipe.spectrumIndices[i]])
            c.strokeStyle=g
            // Smooth falloff using bounded vector strokes, with a thin
            // tinted core. No additional white outline, image or animation.
            const widths=halo.rearDock ? [19,15,11,7,3,1]
                : halo.compact ? [9,7,5,3,1] : [21,17,13,9,5,3,1]
            const alphas=halo.rearDock ? [0.12,0.22,0.36,0.55,0.78,0.95]
                : halo.compact ? [0.065,0.10,0.16,0.25,0.48]
                                      : [0.018,0.025,0.04,0.065,0.12,0.22,0.42]
            for(let i=0;i<widths.length;i++) {
                c.globalAlpha=Math.min(1,alphas[i]*halo.strength)
                c.lineWidth=widths[i]
                if (halo.divider) {
                    c.beginPath()
                    if(halo.verticalDivider){c.moveTo(p+w/2,p);c.lineTo(p+w/2,p+h)}
                    else{c.moveTo(p,p+h/2);c.lineTo(p+w,p+h/2)}
                    c.stroke()
                } else if(halo.flameMode) {
                    // Follow the upright Soul artwork: yellow pools along
                    // the base, orange in the middle, magenta/rose above.
                    // The only two white endpoint accents are opposing
                    // bottom-left and top-right; interpolations follow each
                    // actual horizontal or vertical edge, never a diagonal.
                    const x0=p+.5,y0=p+.5,x1=p+w-.5,y1=p+h-.5;
                    function edge(ax,ay,bx,by,stops,indices){
                        const grad=c.createLinearGradient(ax,ay,bx,by);
                        for(let j=0;j<stops.length;j++)grad.addColorStop(stops[j],halo.palette[indices[j]]);
                        c.strokeStyle=grad;c.beginPath();c.moveTo(ax,ay);c.lineTo(bx,by);c.stroke();
                    }
                    c.lineCap="square";
                    edge(x0,y1,x1,y1,[0,.08,.82,1],[0,1,1,1]);
                    edge(x0,y0,x0,y1,[0,.25,.53,.88,1],[4,3,2,1,0]);
                    edge(x1,y0,x1,y1,[0,.09,.30,.54,.90,1],[0,4,3,2,1,1]);
                    edge(x0,y0,x1,y0,[0,.30,.75,.92,1],[4,3,4,4,0]);
                    c.lineCap="butt";
                } else {
                    c.strokeRect(p+.5,p+.5,Math.max(0,w-1),Math.max(0,h-1))
                }
            }
            c.globalAlpha=1
        }
    }
}
