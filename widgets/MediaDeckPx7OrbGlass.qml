import QtQuick
import "MediaDeckPx7OrbGeometry.js" as Orb

// Paint-only glass: the existing rotor well owns input and transport.
Canvas {
    id: glass
    required property real apertureRadius
    required property var orientation
    property real latchRadius: 0
    property color latchInk: "#8ea8bb"
    property bool latchDown: false
    property bool latchHot: false
    onLatchRadiusChanged: requestPaint()
    onLatchInkChanged: requestPaint()
    onLatchDownChanged: requestPaint()
    onLatchHotChanged: requestPaint()
    onOrientationChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onApertureRadiusChanged: requestPaint()
    onPaint: {
        const c=getContext("2d"),r=apertureRadius,q=orientation;
        c.reset();
        if (r<5) return;
        c.translate(width/2,height/2);
        c.beginPath(); c.arc(0,0,r,0,Math.PI*2); c.clip();
        const extent=r*.96, rows=24, columns=32, camera=Orb.viewFrame(q,r);
        // One continuous transmission coat bridges mesh seams and the
        // silhouette at grazing angles. The rotating grain is painted
        // above it; neither medium's artwork supplies the glass color.
        // Straight through the glass stays clear. The thicker grazing
        // path gives the same blue rim to all four physical faces.
        const tint=c.createRadialGradient(0,0,0,0,0,extent);
        tint.addColorStop(0,"rgba(58,150,224,0.035)");
        tint.addColorStop(.48,"rgba(48,116,191,0.065)");
        tint.addColorStop(.77,"rgba(48,116,191,0.18)");
        tint.addColorStop(1,"rgba(42,113,190,0.48)");
        c.beginPath(); c.arc(0,0,extent,0,Math.PI*2);
        c.fillStyle=tint; c.fill();
        function vertex(lat,lon) {
            const p=Orb.skin(lat,lon);
            return Orb.viewVertex(camera,p.x*extent,p.y*extent,p.z*extent);
        }
        for(let j=0;j<rows;j++) for(let i=0;i<columns;i++) {
            const l0=(j/rows-.5)*Math.PI,l1=((j+1)/rows-.5)*Math.PI;
            const a=i/columns*Math.PI*2,b=(i+1)/columns*Math.PI*2;
            const p=Orb.skin((l0+l1)/2,(a+b)/2), n=Orb.viewVertex(camera,p.x,p.y,p.z);
            if(n.z<=extent/(Orb.focalRatio*r))continue;
            const pts=[vertex(l0,a),vertex(l0,b),vertex(l1,b),vertex(l1,a)];
            const scale=Orb.sphereFactor/(1-n.z/camera.focal);
            const light=Math.max(0,-.23*n.x/scale-.58*n.y/scale+.72*n.z);
            const finish=Orb.skinFinish(p,light);
            const grazing=Math.max(0,Math.min(1,Math.hypot(n.x,n.y)/extent));
            const transmission=.17+.83*grazing*grazing;
            const ink=Qt.rgba(finish[0],finish[1],finish[2],finish[3]*transmission);
            c.beginPath(); c.moveTo(pts[0].x,pts[0].y);
            for(const k of pts)c.lineTo(k.x,k.y);
            c.closePath();c.fillStyle=ink;c.fill();
        }
        // The raised shell keeps the same physical latch registration.
        // Do not draw a second actuator over the closed globe's plunger.
        if (latchRadius>0) {
            c.beginPath();c.arc(0,0,latchRadius,0,Math.PI*2);
            c.strokeStyle=Qt.alpha(latchInk,latchDown ? .95 : latchHot ? .78 : .42);
            c.lineWidth=1.15;
            c.stroke();
        }
    }
}
