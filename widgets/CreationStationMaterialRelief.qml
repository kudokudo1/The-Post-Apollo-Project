import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief
import "CreationStationLiquidBody.js" as LiquidBody
import "../components/SurfaceContourGeometry.js" as Contour
import "CreationStationNegativeRecipe.js" as Negative

// Dedicated, opt-in geometry inspector. Canvas draws the actual projected
// XYZ mesh and 3D strand segments. No QRhi/shader requirement or global route.
Canvas {
    id: specimen
    objectName:"creationStationMaterialRelief"
    required property var parameters
    required property var settings
    readonly property color sourcePlasticPurple:Colors.forestPlastic("apollo-purple").base
    readonly property color sourcePlasticBlack:Colors.forestPlastic("post-apollo-black").base
    readonly property var materialParameters: {
        if(!parameters)return parameters;
        let color=null;
        if(parameters.pattern==="aluminum")color=Colors.hifiBrushedKeyBase(Colors.black);
        else if(parameters.pattern==="plastic-purple")color=sourcePlasticPurple;
        else if(parameters.pattern==="plastic-black")color=sourcePlasticBlack;
        return color?Object.assign({},parameters,{materialBase:[color.r,color.g,color.b]}):parameters;
    }
    property var lightSource:null
    property bool compactLightPreview:false
    property var canvasDraft:null
    property var motionController:null
    readonly property var waterMotion:motionController&&motionController.waterMotionEnabled&&parameters&&parameters.pattern==="waves"
        ?Object.assign({},motionController.waterSettings,{phase:motionController.waterPhase}):null
    readonly property bool bodyActive:target===""&&motionController&&parameters&&parameters.pattern==="waves"&&motionController.waterGeometry==="body"
    onBodyActiveChanged:scheduleRebuild(true)
    readonly property bool waterClockRunning:waterMotion!==null&&motionController.waterPlaying&&visible&&available
        &&(bodyActive||settings.height!==0)&&parameters.density>0&&parameters.strength>0&&waterMotion.amplitude>0
        &&(target===""||domains!==null)&&(scene!==null||rebuilding)
    property int frameCount:0
    onWaterMotionChanged:scheduleRebuild(false)
    Timer {
        id:waterClock
        interval:125;repeat:true;running:specimen.waterClockRunning
        property double lastTick:0
        onRunningChanged:if(running)lastTick=Date.now()
        onTriggered: {
            const now=Date.now(),elapsed=(now-lastTick)/1000;
            lastTick=now;
            if(!specimen.rebuilding)specimen.motionController.advanceWater(elapsed);
        }
    }
    property string target:""
    readonly property var domains:target!=="" && canvasDraft ? Relief.makeDomains(
        target==="shape"?[canvasDraft.selectedShape]:canvasDraft.shapes,
        target==="shape"?{centerX:canvasDraft.selectedShape.centerX,centerY:canvasDraft.selectedShape.centerY,
            width:canvasDraft.selectedShape.logicalWidth,height:canvasDraft.selectedShape.logicalHeight}:canvasDraft.bounds,
        target==="form",Contour.polygon,Negative.bounds,Contour.starOutline) : null
    property var scene:null
    property bool rebuilding:false
    function scheduleRebuild(clear) {
        if(clear)scene=null;
        rebuilding=true;
        rebuildTimer.restart();
    }
    onMaterialParametersChanged:scheduleRebuild(false)
    onSettingsChanged:scheduleRebuild(false)
    onLightSourceChanged:{
        // Animated source intensity is sampled by the existing bounded
        // renderer. Coalesce rather than restarting the timer every frame,
        // which would starve recomposition until the motion ends.
        rebuilding=true;
        if(!rebuildTimer.running)rebuildTimer.start();
    }
    onTargetChanged:scheduleRebuild(true)
    onDomainsChanged:scheduleRebuild(true)
    Component.onCompleted:scheduleRebuild(true)
    Timer {
        id: rebuildTimer
        interval:32
        onTriggered: {
            specimen.scene=specimen.bodyActive?LiquidBody.build(specimen.materialParameters,specimen.settings,specimen.waterMotion):specimen.target==="" ? Relief.buildScene(specimen.materialParameters,specimen.settings,specimen.waterMotion,specimen.lightSource,specimen.compactLightPreview)
                : Relief.buildAssembly(specimen.materialParameters,specimen.settings,specimen.domains,specimen.waterMotion,specimen.lightSource)
            specimen.rebuilding=false;
            specimen.frameCount++;
        }
    }
    GohuText {
        anchors.centerIn:parent
        width:Math.max(0,parent.width-12)
        horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
        text:specimen.rebuilding?"BUILDING 3D GEOMETRY":specimen.target!==""&&specimen.domains===null?"CONTOUR RELIEF NOT SUPPORTED / USE 2D":"NO VISIBLE GEOMETRY / PREVIEW LIMIT"
        color:Colors.cyan;font.pixelSize:10
        visible:specimen.scene===null
    }
    readonly property real renderScale:scene&&width>=8&&height>=8?
        Math.max(0,Math.min((width-12)/(scene.bounds.maxX-scene.bounds.minX),(height-12)/(scene.bounds.maxY-scene.bounds.minY))):0
    readonly property real renderOffsetX:scene?width/2-(scene.bounds.minX+scene.bounds.maxX)*renderScale/2:0
    readonly property real renderOffsetY:scene?height/2-(scene.bounds.minY+scene.bounds.maxY)*renderScale/2:0
    antialiasing:true
    onSceneChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onPaint: {
        const c=getContext("2d");
        c.reset();c.clearRect(0,0,width,height);
        if(!scene||width<8||height<8)return;
        const scale=renderScale,cx=renderOffsetX,cy=renderOffsetY;
        function rgb(hex){return [1,3,5].map(i=>parseInt(hex.slice(i,i+2),16));}
        function interpolatedBrush(item,pts) {
            const colors=item.vertexColors;
            if(!colors||colors.length!==3)return item.color;
            // Fit the luminance plane to all three projected vertices.
            // Adjacent facets then agree along shared edges rather than
            // picking different gradient axes. RGB channels share the
            // same material pigment, so one bounded plane is sufficient
            // for the local diffuse/highlight interpolation.
            const values=colors.map(hex=>{const a=rgb(hex);return .2126*a[0]+.7152*a[1]+.0722*a[2];});
            const p=pts[0],q=pts[1],r=pts[2];
            const ax=q.x-p.x,ay=q.y-p.y,bx=r.x-p.x,by=r.y-p.y;
            const det=ax*by-ay*bx;
            if(Math.abs(det)*scale*scale<.12)return item.color;
            const u=values[1]-values[0],v=values[2]-values[0];
            const gx=(u*by-v*ay)/det,gy=(ax*v-bx*u)/det,n=gx*gx+gy*gy;
            const order=[0,1,2].sort((a,b)=>values[a]-values[b]);
            const lo=order[0],hi=order[2],range=values[hi]-values[lo];
            if(range<2||n<.00001)return item.color;
            const start=pts[lo],end={x:start.x+gx*range/n,y:start.y+gy*range/n};
            const gradient=c.createLinearGradient(cx+start.x*scale,cy+start.y*scale,cx+end.x*scale,cy+end.y*scale);
            gradient.addColorStop(0,colors[lo]);
            const middle=(values[order[1]]-values[lo])/range;
            if(middle>.03&&middle<.97)gradient.addColorStop(middle,colors[order[1]]);
            gradient.addColorStop(1,colors[hi]);
            return gradient;
        }
        const flatPrintSwatch=target===""&&Relief.animalPrint(materialParameters.pattern)&&scene.points;
        for(const item of scene.elements) {
            // The swatch's actual top is a zero-Z plane. Sample its
            // pigment continuously in projected coordinates, rather than
            // aliasing fine markings at the coarser geometry vertices.
            if(flatPrintSwatch&&item.vertexColors)continue;
            const pts=item.points;
            // Flat top projection collapses vertical side edges. Do not
            // stroke their zero-area triangles off the actual paint face.
            if((materialParameters.pattern==="paint"||Relief.animalPrint(materialParameters.pattern))&&pts.length===3&&Math.abs(
                (pts[1].x-pts[0].x)*(pts[2].y-pts[0].y)-(pts[1].y-pts[0].y)*(pts[2].x-pts[0].x))<1e-8)continue;
            c.beginPath();c.moveTo(cx+pts[0].x*scale,cy+pts[0].y*scale);
            for(let i=1;i<pts.length;i++)c.lineTo(cx+pts[i].x*scale,cy+pts[i].y*scale);
            if(item.kind!=="strand") {
                c.closePath();
                const brush=interpolatedBrush(item,pts);
                c.fillStyle=brush;c.fill();
                // Same interpolant covers subpixel cracks without drawing
                // a contrasting triangle grid.
                c.strokeStyle=brush;c.lineWidth=specimen.bodyActive&&item.vertexColors?.9:item.vertexColors&&(materialParameters.pattern==="paint"||Relief.animalPrint(materialParameters.pattern))?1.2:item.vertexColors&&Relief.colorField(materialParameters.pattern)?.92:.35;c.stroke();
            } else {
                c.strokeStyle=item.color;c.lineWidth=Math.max(.55,item.width*scale);
                c.lineCap="round";c.stroke();
            }
        }
        if(flatPrintSwatch) {
            const first=scene.points[0][0],last=scene.points[scene.points.length-1][scene.points[0].length-1],
                left=cx+first.x*scale,right=cx+last.x*scale,
                top=cy+Relief.project(first,settings.tilt).y*scale,bottom=cy+Relief.project(last,settings.tilt).y*scale,
                light=Relief.direction(settings.lightAngle,settings.lightElevation),
                view=Relief.direction(90,90-settings.tilt),normal=Relief.vector(0,0,1),
                gloss=settings.gloss/100*Relief.glossFactor(materialParameters.pattern);
            const cols=Math.max(24,Math.min(208,Math.ceil((right-left)/1.35))),
                rows=Math.max(16,Math.min(250,Math.ceil((bottom-top)/1.35)));
            c.save();c.beginPath();c.rect(left,top,right-left,bottom-top);c.clip();
            for(let j=0;j<rows;j++){
                const z0=first.y+(last.y-first.y)*j/(rows-1),yy=top+(bottom-top)*j/rows,
                    grad=c.createLinearGradient(left,yy,right,yy);
                for(let i=0;i<=cols;i++){
                    const x0=first.x+(last.x-first.x)*i/cols,
                        pigment=Relief.animalColorAt(materialParameters,x0,z0);
                    grad.addColorStop(i/cols,Relief.colorString(Relief.shade(normal,light,view,pigment,gloss)));
                }
                c.fillStyle=grad;c.fillRect(left,yy,right-left,Math.ceil((bottom-top)/rows)+.1);
            }
            c.restore();
        }
    }
}
