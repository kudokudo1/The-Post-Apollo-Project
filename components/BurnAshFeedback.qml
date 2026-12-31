import QtQuick
import "EnergyPixelFire.js" as PixelFire

// The existing Ash combustion renderer's exact pixel/spark recipe, oriented
// vertically so its negative-x released ember travel becomes negative y
// (up). No operation authority, new particle physics, audio or telemetry.
Item{
    id:root
    property string phase:"idle"
    property bool reducedMotion:false
    // Playback time is visual only; owners still commit and acknowledge immediately.
    readonly property real playbackRate:.50
    readonly property int presentationDurationMs:reducedMotion?220:Math.ceil((.42+1.36)/playbackRate*1000)+160
    property real elapsed:0
    property double startedAt:0
    readonly property var fireState:PixelFire.extinguish(phase,elapsed,reducedMotion,"ash-trail")
    readonly property var pixels:PixelFire.fire(Math.max(4,Math.min(width,height)),elapsed,reducedMotion,"ash-trail",0)
    readonly property var embers:fireState.cooling?PixelFire.releasedEmbers(fireState.cool):pixels.embers
    readonly property bool active:visible&&!reducedMotion&&(phase==="running"||((phase==="success"||phase==="failure")&&fireState.active))
    onPhaseChanged:{elapsed=0;startedAt=Date.now();paint.requestPaint()}
    onVisibleChanged:paint.requestPaint()
    onReducedMotionChanged:paint.requestPaint()
    Timer{interval:40;repeat:true;running:root.active;onTriggered:{root.elapsed=(Date.now()-root.startedAt)/1000*root.playbackRate;paint.requestPaint();}}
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
                cx=width*.5,cy=height*.64;
            // Same authored EnergyProgressFace fire palette and cooled
            // releasedEmbers. Map horizontal source x→vertical y only.
            const palette=["#D34A18","#F48B1B","#FFD05A","#FFF3B0"];
            c.save();c.globalAlpha=f.flame*.68;
            for(const cell of p.cells){
                c.fillStyle=palette[cell.heat];c.fillRect(cx+cell.y*u*f.scale,cy+cell.x*u*f.scale,u*f.scale,u*f.scale);
            }
            c.restore();
            for(const ember of root.embers){c.save();c.globalAlpha=ember.alpha*f.embers;c.fillStyle=palette[ember.heat];c.fillRect(cx+ember.y*u,cy+ember.x*u,u,u);c.restore();}
        }
    }
}
