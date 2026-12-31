import QtQuick
import "EnergyPixelFire.js" as PixelFire
import "EnergyFireMaterial.js" as Material

// The existing Ash combustion renderer's exact pixel/spark recipe, oriented
// vertically so its negative-x released ember travel becomes negative y
// (up). No operation authority, new particle physics, audio or telemetry.
Item{
    id:root
    property string phase:"idle"
    property bool reducedMotion:false
    // Direct reuse of the supplied Burn Away material contour, rotated so
    // its progress axis travels upward. Only verified success consumes art.
    property bool paintArtwork:true
    property bool receiptBody:false
    readonly property bool artworkReady:artSource.status===Image.Ready
    readonly property real sweepSeconds:.9
    readonly property real burnedFraction:phase==="success"&&!reducedMotion
        ? Material.geometry("burn-away",elapsed/sweepSeconds,height,width).fraction : 0
    readonly property real frontY:height*(1-burnedFraction)
    readonly property string fireMode:phase==="success"?"burn-away":"ash-trail"
    readonly property string firePhase:phase==="success"&&burnedFraction<1?"running":phase
    readonly property real fireElapsed:phase==="success"?Math.max(0,elapsed-sweepSeconds):elapsed
    property real dispersal:0
    property point dispersalOrigin:Qt.point(width/2,height/2)
    onDispersalChanged:paint.requestPaint()
    // Playback time is visual only; owners still commit and acknowledge immediately.
    readonly property real playbackRate:.50
    readonly property int presentationDurationMs:reducedMotion?220:Math.ceil((sweepSeconds+.42+1.48)/playbackRate*1000)+160
    property real elapsed:0
    property double startedAt:0
    readonly property var fireState:PixelFire.extinguish(firePhase,fireElapsed,reducedMotion,fireMode)
    readonly property var pixels:PixelFire.fire(Math.max(4,Math.min(width,height)*(phase==="success"?.52:1)),elapsed,reducedMotion,fireMode,0)
    readonly property var embers:fireState.cooling?PixelFire.releasedEmbers(fireState.cool):pixels.embers
    readonly property bool active:visible&&!reducedMotion&&(phase==="running"||((phase==="success"||phase==="failure")&&fireState.active))
    onPhaseChanged:{elapsed=0;startedAt=Date.now();paint.requestPaint();material.requestPaint()}
    onVisibleChanged:{paint.requestPaint();material.requestPaint()}
    onReducedMotionChanged:{paint.requestPaint();material.requestPaint()}
    Timer{interval:40;repeat:true;running:root.active;onTriggered:{root.elapsed=(Date.now()-root.startedAt)/1000*root.playbackRate;paint.requestPaint();material.requestPaint();}}
    Image {
        id:artSource;visible:false
        source:"../assets/icons/burn.svg"
        sourceSize:Qt.size(Math.max(1,Math.ceil(root.width)),Math.max(1,Math.ceil(root.height)))
    }
    Canvas {
        id:material
        anchors.fill:parent
        visible:root.receiptBody
        renderTarget:Canvas.Image
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            const c=getContext("2d");if(!c)return;c.clearRect(0,0,width,height);
            if(root.phase!=="success"||root.reducedMotion||!root.visible||!root.artworkReady)return;
            const edge=root.burnedFraction*height;
            if(edge>=height)return;
            c.save();c.translate(0,height);c.rotate(-Math.PI/2);
            if(edge<=0){c.fillStyle=Colors.black;c.fillRect(0,0,height,width);c.strokeStyle=Colors.red;c.lineWidth=1;c.strokeRect(.5,.5,height-1,width-1);}
            else Material.drawRemaining(c,0,0,height,width,edge,root.fireState.heat,Colors.red,0,false);
            c.restore();
        }
    }
    // Software-compatible actual SVG alpha clip. Pixel-wide strips sample
    // the exact same piecewise-linear contour as drawRemaining; no opaque
    // overlay or synthetic glyph, and no full-frame shader/readback.
    Item {
        id:art
        objectName:"burnErodedArtwork"
        anchors.fill:parent
        visible:root.phase==="success"&&!root.reducedMotion&&root.paintArtwork&&root.artworkReady
        readonly property real side:Math.max(1,Math.min(width,height)-4)
        readonly property int strips:Math.max(1,Math.min(64,Math.ceil(width)))
        Repeater{
            model:art.visible?art.strips:0
            Item {
                required property int index
                x:Math.floor(index*art.width/art.strips)
                width:index===art.strips-1?art.width-x:Math.floor((index+1)*art.width/art.strips)-x
                height:root.burnedFraction<=0?art.height:Math.max(0,root.frontY-Material.remainingIntrusion((index+.5)/art.strips,root.frontY,art.width))
                clip:true
                Image {
                    x:(art.width-art.side)/2-parent.x;y:(art.height-art.side)/2
                    width:art.side;height:art.side
                    source:artSource.source;sourceSize:artSource.sourceSize
                    fillMode:Image.PreserveAspectFit;smooth:true
                }
            }
        }
    }
    Canvas{
        id:paint
        objectName:"burnAshPixels"
        x:-root.width*.5;y:-root.height
        width:root.width*2;height:root.height*2
        renderTarget:Canvas.Image
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            const c=getContext("2d");if(!c)return;c.clearRect(0,0,width,height);
            if(!root.visible||root.reducedMotion||!root.fireState.active)return;
            const f=root.fireState,p=root.pixels,u=p.unit,
                cx=width*.5,cy=root.phase==="success"?root.frontY-paint.y+Math.min(root.width,root.height)*.12:height*.64;
            // Same authored EnergyProgressFace fire palette and cooled
            // releasedEmbers. Map horizontal source x→vertical y only.
            const palette=["#D34A18","#F48B1B","#FFD05A","#FFF3B0"];
            // Displacement radiates away from the actual pointer in canvas
            // coordinates, preserving the same authored fire/ember pixels.
            const originX=root.dispersalOrigin.x-paint.x,originY=root.dispersalOrigin.y-paint.y;
            function pushed(x,y){
                const dx=x-originX,dy=y-originY,d=Math.max(.1,Math.hypot(dx,dy));
                const reach=root.dispersal*Math.min(root.width,root.height)*.82;
                return [x+dx/d*reach,y+dy/d*reach];
            }
            c.save();c.globalAlpha=f.flame*.68;
            for(const cell of p.cells){
                const q=pushed(cx+cell.y*u*f.scale,cy+(root.phase==="success"?-cell.x:cell.x)*u*f.scale);c.fillStyle=palette[cell.heat];c.fillRect(q[0],q[1],u*f.scale,u*f.scale);
            }
            c.restore();
            for(const ember of root.embers){c.save();c.globalAlpha=ember.alpha*f.embers;const q=pushed(cx+ember.y*u,cy+ember.x*u);c.fillStyle=palette[ember.heat];c.fillRect(q[0],q[1],u,u);c.restore();}
        }
    }
}
