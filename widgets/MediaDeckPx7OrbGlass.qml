import QtQuick
import "MediaDeckPx7OrbGeometry.js" as Orb

// Paint-only glass: the existing rotor well owns input and transport.
Canvas {
    id: glass
    required property real apertureRadius
    required property var orientation
    onOrientationChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onApertureRadiusChanged: requestPaint()
    onPaint: {
        const c=getContext("2d"),r=apertureRadius,q=orientation;
        c.reset();
        if (r<5) return;
        c.translate(width/2,height/2);
        c.beginPath(); c.arc(0,0,r,0,Math.PI*2); c.clip();
        const extent=r*.96, rows=17, columns=32, camera=Orb.viewFrame(q,r);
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
            const shine=Math.pow(light,6), band=Math.abs(p.z)<.14;
            const ink=band ? Qt.rgba(.37,.30,.44,.32+.25*light)
                : p.z>0 ? Qt.rgba(.30,.62,.76,.04+.30*shine)
                : Qt.rgba(.58,.35,.52,.05+.25*shine);
            c.beginPath(); c.moveTo(pts[0].x,pts[0].y);
            for(const k of pts)c.lineTo(k.x,k.y);
            c.closePath();c.fillStyle=ink;c.fill();
        }
    }
}
