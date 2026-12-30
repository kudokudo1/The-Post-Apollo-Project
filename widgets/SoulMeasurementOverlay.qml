import QtQuick
import "../components"

// Native viewport-only construction lines and angle arc; no artwork pixels,
// no content serialization. Existing document camera supplies zoom and pan.
Canvas{
    id:root
    objectName:"soulMeasurementOverlay"
    required property var points
    required property string mode
    required property real zoom
    required property real panX
    required property real panY
    visible:!!points&&points.length>0
    renderTarget:Canvas.Image
    onPointsChanged:requestPaint()
    onModeChanged:requestPaint()
    onZoomChanged:requestPaint()
    onPanXChanged:requestPaint()
    onPanYChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
        if(!points?.length||zoom<=0)return;
        function at(p){return [p[0]*zoom-panX,p[1]*zoom-panY];}
        const center=at(points[0]);ctx.lineWidth=1.5;ctx.lineCap="round";
        ctx.strokeStyle="#ffd84f";ctx.fillStyle="#ffd84f";
        function dot(p){ctx.beginPath();ctx.arc(p[0],p[1],3,0,2*Math.PI);ctx.fill();}
        dot(center);
        for(let i=1;i<points.length;i++){const p=at(points[i]);ctx.beginPath();ctx.moveTo(center[0],center[1]);ctx.lineTo(p[0],p[1]);ctx.stroke();dot(p);}
        if(mode==="protractor"&&points.length===3){
            const a=at(points[1]),b=at(points[2]);
            const aa=Math.atan2(a[1]-center[1],a[0]-center[0]),bb=Math.atan2(b[1]-center[1],b[0]-center[0]);
            let d=bb-aa;while(d>Math.PI)d-=2*Math.PI;while(d< -Math.PI)d+=2*Math.PI;
            const radius=Math.max(5,Math.min(42,Math.hypot(a[0]-center[0],a[1]-center[1])*.45,Math.hypot(b[0]-center[0],b[1]-center[1])*.45));
            ctx.strokeStyle="#ef74d9";ctx.beginPath();ctx.arc(center[0],center[1],radius,aa,aa+d,d<0);ctx.stroke();
        }
    }
}
