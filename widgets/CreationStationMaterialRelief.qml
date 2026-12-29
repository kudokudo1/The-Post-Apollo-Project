import QtQuick
import "CreationStationMaterialRelief.js" as Relief

// Dedicated, opt-in geometry inspector. Canvas draws the actual projected
// XYZ mesh and 3D strand segments. No QRhi/shader requirement or global route.
Canvas {
    id: specimen
    objectName:"creationStationMaterialRelief"
    required property var parameters
    required property var settings
    readonly property var scene:Relief.buildScene(parameters,settings)
    antialiasing:true
    onSceneChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onPaint: {
        const c=getContext("2d");
        c.reset();c.clearRect(0,0,width,height);
        if(!scene||width<8||height<8)return;
        const bounds=scene.bounds;
        const scale=Math.min((width-12)/(bounds.maxX-bounds.minX),(height-12)/(bounds.maxY-bounds.minY));
        const cx=width/2-(bounds.minX+bounds.maxX)*scale/2,cy=height/2-(bounds.minY+bounds.maxY)*scale/2;
        for(const item of scene.elements) {
            const pts=item.points;
            c.beginPath();c.moveTo(cx+pts[0].x*scale,cy+pts[0].y*scale);
            for(let i=1;i<pts.length;i++)c.lineTo(cx+pts[i].x*scale,cy+pts[i].y*scale);
            if(item.kind==="facet") {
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
