import QtQuick
import "../components"
Canvas{
    id:root
    required property var receipt
    required property real zoom
    required property real panX
    required property real panY
    visible:!!receipt;renderTarget:Canvas.Image
    onReceiptChanged:requestPaint()
    onZoomChanged:requestPaint()
    onPanXChanged:requestPaint()
    onPanYChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        const c=getContext("2d");c.clearRect(0,0,width,height);if(!receipt?.points.length)return;
        c.strokeStyle=Colors.rose;c.globalAlpha=.6;c.lineWidth=1;c.beginPath();const p=receipt.points;
        c.moveTo(p[0][0]*zoom-panX,p[0][1]*zoom-panY);for(let i=1;i<p.length;i++)c.lineTo(p[i][0]*zoom-panX,p[i][1]*zoom-panY);c.stroke();
        const last=p[p.length-1];c.beginPath();c.arc(last[0]*zoom-panX,last[1]*zoom-panY,receipt.radius*zoom,0,Math.PI*2);c.stroke();c.globalAlpha=1;
    }
}
