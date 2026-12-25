import QtQuick

// The same outer grazing reflection belongs to either pose of the glass.
// No body fill: the lifted shell must remain transparent over the open well.
Canvas {
    id: rim
    anchors.fill: parent
    required property real apertureRadius
    required property color capInk
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onApertureRadiusChanged: requestPaint()
    onCapInkChanged: requestPaint()
    onPaint: {
        const c=getContext("2d"),r=apertureRadius;
        c.reset();
        c.clearRect(0,0,width,height);
        if (r<5) return;
        c.translate(width/2,height/2);
        c.beginPath();c.arc(0,0,r,0,Math.PI*2);c.clip();
        const glint=c.createRadialGradient(0,0,r*.63,0,0,r);
        glint.addColorStop(0,"transparent");
        glint.addColorStop(.54,"#007e96aa");
        glint.addColorStop(.88,"#31677690");
        glint.addColorStop(.98,"#617988a5");
        glint.addColorStop(1,"#bd150d20");
        c.fillStyle=glint;c.fillRect(-r,-r,r*2,r*2);
        c.beginPath();c.arc(0,0,r*.955,3.62,5.36);
        c.strokeStyle=Qt.alpha(capInk,.34);c.lineWidth=Math.max(.65,r*.009);c.stroke();
        c.beginPath();c.arc(0,0,r*.914,.53,1.34);
        c.strokeStyle="#487c84a1";c.stroke();
    }
}
