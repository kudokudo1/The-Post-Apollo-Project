import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief
import "../components/SurfaceContourGeometry.js" as Contour
import "CreationStationNegativeRecipe.js" as Negative

// Dedicated, opt-in geometry inspector. Canvas draws the actual projected
// XYZ mesh and 3D strand segments. No QRhi/shader requirement or global route.
Canvas {
    id: specimen
    objectName:"creationStationMaterialRelief"
    required property var parameters
    required property var settings
    property var canvasDraft:null
    property string target:""
    readonly property var domains:target!=="" && canvasDraft ? Relief.makeDomains(
        target==="shape"?[canvasDraft.selectedShape]:canvasDraft.shapes,
        target==="shape"?{centerX:canvasDraft.selectedShape.centerX,centerY:canvasDraft.selectedShape.centerY,
            width:canvasDraft.selectedShape.logicalWidth,height:canvasDraft.selectedShape.logicalHeight}:canvasDraft.bounds,
        target==="form",Contour.polygon,Negative.bounds) : null
    property var scene:null
    property bool rebuilding:false
    function scheduleRebuild(clear) {
        if(clear)scene=null;
        rebuilding=true;
        rebuildTimer.restart();
    }
    onParametersChanged:scheduleRebuild(false)
    onSettingsChanged:scheduleRebuild(false)
    onTargetChanged:scheduleRebuild(true)
    onDomainsChanged:scheduleRebuild(true)
    Component.onCompleted:scheduleRebuild(true)
    Timer {
        id: rebuildTimer
        interval:32
        onTriggered: {
            specimen.scene=specimen.target==="" ? Relief.buildScene(specimen.parameters,specimen.settings)
                : Relief.buildAssembly(specimen.parameters,specimen.settings,specimen.domains)
            specimen.rebuilding=false;
        }
    }
    GohuText {
        anchors.centerIn:parent
        width:Math.max(0,parent.width-12)
        horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
        text:specimen.rebuilding?"BUILDING 3D GEOMETRY":"NO VISIBLE GEOMETRY / PREVIEW LIMIT"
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
        for(const item of scene.elements) {
            const pts=item.points;
            c.beginPath();c.moveTo(cx+pts[0].x*scale,cy+pts[0].y*scale);
            for(let i=1;i<pts.length;i++)c.lineTo(cx+pts[i].x*scale,cy+pts[i].y*scale);
            if(item.kind!=="strand") {
                c.closePath();c.fillStyle=item.color;c.fill();
                // Same-facet edge coverage prevents subpixel cracks between
                // adjacent triangles in the software Canvas path.
                c.strokeStyle=item.color;c.lineWidth=.35;c.stroke();
            } else {
                c.strokeStyle=item.color;c.lineWidth=Math.max(.55,item.width*scale);
                c.lineCap="round";c.stroke();
            }
        }
    }
}
