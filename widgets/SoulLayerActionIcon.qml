import QtQuick

// Compact monochrome line art in the existing ActionButton face. Transfer
// keeps the upper sheet; combine collapses both sheets into one lower sheet.
Canvas {
    id:icon
    required property string kind
    required property color ink
    onInkChanged:requestPaint()
    onKindChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
        const d=Math.min(width,height)/16;
        c.translate((width-16*d)/2,(height-16*d)/2);c.scale(d,d);
        c.lineWidth=1.3;c.strokeStyle=ink;c.fillStyle=ink;c.lineCap="round";c.lineJoin="round";
        if(kind==="duplicate"){
            // Two independently outlined sheets, with the front occluding
            // the rear sheet just as the actual duplicate sits above.
            c.beginPath();c.moveTo(3,10);c.lineTo(1.5,10);c.lineTo(1.5,2);c.lineTo(11,2);c.lineTo(11,4);c.stroke();
            c.strokeRect(4.5,5,10,9);return;
        }
        c.strokeRect(2.5,2.5,11,4);
        c.strokeRect(2.5,10,11,4);
        if(kind==="transfer"){
            c.beginPath();c.moveTo(8,5);c.lineTo(8,11.5);c.moveTo(5.8,9.3);c.lineTo(8,11.5);c.lineTo(10.2,9.3);c.stroke();
        }else{
            c.beginPath();c.moveTo(4,7);c.lineTo(8,11.7);c.lineTo(12,7);c.stroke();
            c.fillRect(5,12,6,1);
        }
    }
}
