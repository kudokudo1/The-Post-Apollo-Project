import QtQuick

// The same monochrome line-art treatment as SoulLayerActionIcon. These are
// type-filter pictograms, not new operation buttons or changes to layer ink.
Canvas {
    id: icon
    required property string kind
    required property color ink
    renderTarget:Canvas.Image
    onInkChanged:requestPaint()
    onKindChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onAvailableChanged:if(available)requestPaint()
    onPaint:{
        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
        const d=Math.min(width,height)/16;if(d<=0)return;
        c.translate((width-16*d)/2,(height-16*d)/2);c.scale(d,d);
        c.lineWidth=1.3;c.strokeStyle=ink;c.fillStyle=ink;c.lineCap="round";c.lineJoin="round";
        if(kind==="pixel"){
            c.strokeRect(1.5,2.5,13,11);
            c.beginPath();c.arc(5,6,1.4,0,2*Math.PI);c.fill();
            c.beginPath();c.moveTo(2,12.5);c.lineTo(6,9);c.lineTo(8,11);c.lineTo(11,7);c.lineTo(14,11);c.stroke();
        }else if(kind==="adjustment"){
            c.beginPath();c.arc(8,8,6,0,2*Math.PI);c.stroke();
            c.beginPath();c.arc(8,8,5.5,Math.PI/2,3*Math.PI/2);c.closePath();c.fill();
        }else if(kind==="text"){
            c.beginPath();c.moveTo(2.5,3);c.lineTo(13.5,3);c.moveTo(8,3);c.lineTo(8,13);c.moveTo(5,13);c.lineTo(11,13);c.stroke();
        }else if(kind==="vector"){
            c.strokeRect(3,3,10,10);
            for(const p of [[2,2],[12,2],[2,12],[12,12]])c.fillRect(p[0],p[1],2,2);
        }else if(kind==="file"){
            c.beginPath();c.moveTo(3,1.5);c.lineTo(10,1.5);c.lineTo(13.5,5);c.lineTo(13.5,14.5);c.lineTo(3,14.5);c.closePath();c.stroke();
            c.beginPath();c.moveTo(10,1.5);c.lineTo(10,5);c.lineTo(13.5,5);c.stroke();
            c.strokeRect(5.5,7.5,5.5,4);c.beginPath();c.moveTo(7,9.5);c.lineTo(9.5,9.5);c.stroke();
        }
    }
}
