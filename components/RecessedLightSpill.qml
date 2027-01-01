import QtQuick
import "PrismArtwork.js" as Artwork

// Local optical spill, not a perimeter stroke. The fixed socket and moving
// cap are the actual authored geometry. A bounded, antialiased distance field
// models light beneath the cap. An optional subordinate reflected spill
// follows only exposed gaps onto the nearby housing. No sampled item,
// hard perimeter stroke, per-frame timer, or input surface.
Canvas {
    id: spill
    required property rect capRect
    property rect socketRect: Qt.rect(0,0,width,height)
    property bool housingSpill: false
    property var socketContour: null
    property var capContour: null
    property real socketRadius: 0
    property real capRadius: 0
    property string spectrum: "close"
    property real strength: 1
    property color solidColor: Colors.red
    readonly property bool flameMode: spectrum === "soul"
    readonly property bool cubeMode: spectrum === "cube"
    readonly property bool solidMode: spectrum === "close"
    readonly property bool prismMode: spectrum === "prism"
    readonly property bool prismOpenMode: spectrum === "prism-open"
    // Exact established native Prism border recipe, not a new hue ramp.
    readonly property var prismGeometry: Artwork.prismGeometry()
    readonly property var prismBorderColors: [Colors.orange,Colors.yellow,Colors.green,
        Colors.cyan,Colors.blue,Colors.purple,Colors.magenta]
    readonly property var prismBorderInks: prismGeometry.spectrumIndices.map(i=>prismBorderColors[i])
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Immediate
    contextType: "2d"
    enabled: false
    Accessible.ignored: true
    onCapRectChanged: requestPaint()
    onSocketContourChanged: requestPaint()
    onCapContourChanged: requestPaint()
    onSocketRectChanged: requestPaint()
    onHousingSpillChanged: requestPaint()
    onPrismBorderInksChanged: requestPaint()
    onSocketRadiusChanged: requestPaint()
    onCapRadiusChanged: requestPaint()
    onSpectrumChanged: requestPaint()
    onSolidColorChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Component.onCompleted: requestPaint()

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi,v)); }
    function ease(v) { const t=clamp(v,0,1); return t*t*(3-2*t); }
    function distance(x,y,rect,radius) {
        const r=clamp(radius,0,Math.min(rect.width,rect.height)/2)
        const a=Math.abs(x-rect.x-rect.width/2)-rect.width/2+r
        const b=Math.abs(y-rect.y-rect.height/2)-rect.height/2+r
        return Math.hypot(Math.max(a,0),Math.max(b,0))+Math.min(Math.max(a,b),0)-r
    }
    function contourDistance(x,y,points) {
        let inside=false,nearest=Infinity;
        for(let i=1;i<points.length;i++) {
            const a=points[i-1],b=points[i],dx=b.x-a.x,dy=b.y-a.y;
            const ax=x-a.x,ay=y-a.y,l=dx*dx+dy*dy;
            if(l>0) {
                const t=clamp((ax*dx+ay*dy)/l,0,1);
                const px=ax-t*dx,py=ay-t*dy;
                nearest=Math.min(nearest,px*px+py*py);
            }
            if ((a.y>y)!==(b.y>y) && x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x)
                inside=!inside;
        }
        return Math.sqrt(nearest)*(inside?-1:1);
    }
    function ramp(t,stops,inks) {
        t=clamp(t,0,1)
        for(let i=1;i<stops.length;++i) if(t<=stops[i]) {
            const a=inks[i-1], b=inks[i], f=(t-stops[i-1])/(stops[i]-stops[i-1])
            return [a.r+(b.r-a.r)*f,a.g+(b.g-a.g)*f,a.b+(b.b-a.b)*f]
        }
        const last=inks[inks.length-1];return [last.r,last.g,last.b]
    }
    function ink(x,y) {
        if(solidMode)return [solidColor.r,solidColor.g,solidColor.b]
        if(prismOpenMode || spectrum==="cube-pressed")return [Colors.magenta.r,Colors.magenta.g,Colors.magenta.b]
        const u=clamp((x-capRect.x)/capRect.width,0,1), v=clamp((y-capRect.y)/capRect.height,0,1)
        if(prismMode)return ramp((u+1-v)/2,prismGeometry.spectrumStops,prismBorderInks)
        if(cubeMode)return ramp((u+1-v)/2,[0,.32,.65,1],
                                [Colors.yellow,Colors.cyan,Colors.magenta,Colors.cyan])
        // Same Soul edge pigments/orientation as PrismBorderGlow; no thin
        // stroke. Blend between four edge ramps through the actual corners.
        const left=ramp(v,[0,.25,.53,.88,1],[Colors.rose,Colors.magenta,Colors.orange,Colors.yellow,Colors.white])
        const right=ramp(v,[0,.09,.30,.54,.90,1],[Colors.white,Colors.rose,Colors.magenta,Colors.orange,Colors.yellow,Colors.yellow])
        const top=ramp(u,[0,.30,.75,.92,1],[Colors.rose,Colors.magenta,Colors.rose,Colors.rose,Colors.white])
        const bottom=ramp(u,[0,.08,.82,1],[Colors.white,Colors.yellow,Colors.yellow,Colors.yellow])
        const dx=(u-.5)*2,dy=(v-.5)*2
        const wx=Math.abs(dx), wy=Math.abs(dy), total=Math.max(.0001,wx+wy)
        const ix=dx<0?left:right, iy=dy<0?top:bottom
        return ix.map((value,i)=>(value*wx+iy[i]*wy)/total)
    }
    onPaint: {
        const c=getContext("2d")
        if(!c)return
        c.clearRect(0,0,width,height)
        // These are tiny physical sockets, never a full surface raster.
        const w=Math.ceil(width),h=Math.ceil(height)
        if(w<1||h<1||w>128||h>128||strength<=0
                || capRect.width<=0||capRect.height<=0)return
        const socket=socketRect
        if(socket.width<=0||socket.height<=0)return
        for(let y=0;y<h;y++) for(let x=0;x<w;x++) {
            let a=0
            // Four independent subpixel samples retain the circular rim's
            // real antialiasing, including when the cap travels off centre.
            for(const sy of [.25,.75]) for(const sx of [.25,.75]) {
                const px=x+sx,py=y+sy
                const wall=-(socketContour ? contourDistance(px,py,socketContour) : distance(px,py,socket,socketRadius))
                const gap=capContour ? contourDistance(px,py,capContour) : distance(px,py,capRect,capRadius)
                if(gap<=0)continue // opaque cap, including its moving edge
                // Two distinct optical scales: a narrow luminous core just
                // inside the exposed cap edge and a much weaker diffuse tail.
                // Fade at both physical boundaries; never paint the opening as
                // one nearly opaque ribbon. The tail drops smoothly to zero.
                const core=Math.exp(-.5*Math.pow((gap-.55)/.62,2))
                const diffuse=Math.exp(-.5*Math.pow((gap-.55)/1.95,2))
                const primary=wall>0&&gap<7
                    ? Math.min(.72,.58*strength)*ease(gap/.40)*ease(wall/1.05)
                        *(.68*core+.32*diffuse)*(1-ease((gap-4.2)/2.8))
                    : 0
                let reflection=0
                if(housingSpill&&Math.abs(wall)<4.4) {
                    // At the fixed wall, the cap-distance minus the outward
                    // socket-distance is the nearest exposed aperture.
                    // A flush/occluded side emits no surrounding light.
                    const aperture=Math.max(0,gap+wall)
                    const d=Math.abs(wall)
                    reflection=.10*Math.min(1.5,strength)*ease(aperture/2)
                        *Math.exp(-.5*Math.pow(d/1.95,2))
                        *(1-ease((d-3)/1.4))
                }
                a+=(primary+reflection*(1-primary))/4
            }
            if(a<=0)continue
            const color=ink(x+.5,y+.5)
            // Native fill avoids Qt's backend-dependent ImageData upload
            // behavior. Only the admitted aperture and near wall are painted.
            c.fillStyle=Qt.rgba(color[0],color[1],color[2],a)
            c.fillRect(x,y,1,1)
        }
    }
}
