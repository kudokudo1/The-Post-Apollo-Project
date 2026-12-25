import QtQuick
import "../components"
import "MediaDeckPx7OrbGeometry.js" as Orb

// One passive physical cap painter, shared by the closed globe and raised lid.
Canvas {
    id: cap
    required property real apertureRadius
    readonly property real projectedOuterRadius: apertureRadius>0
        ? Orb.viewPoint(Orb.identity(),apertureRadius*.236,0,apertureRadius*.695,apertureRadius).x : 0
    property real capFaceDepth: .833
    property real fixedCapPhase: 0
    property color capInk: "#8ea8bb"
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onApertureRadiusChanged: requestPaint()
    onCapFaceDepthChanged: requestPaint()
    onFixedCapPhaseChanged: requestPaint()
    onCapInkChanged: requestPaint()

    function start(c,r) {
        c.reset();
        if (r<5) return false;
        c.translate(width/2,height/2);
        c.beginPath(); c.arc(0,0,r,0,Math.PI*2); c.clip();
        return true;
    }
    function poly(c,points) {
        c.beginPath(); c.moveTo(points[0].x,points[0].y);
        for (let i=1;i<points.length;i++) c.lineTo(points[i].x,points[i].y);
        c.closePath();
    }
    function direction(a,b,c) {
        const x=b.x-a.x,y=b.y-a.y,z=b.z-a.z;
        const u=c.x-a.x,v=c.y-a.y,w=c.z-a.z;
        const n={x:y*w-z*v,y:z*u-x*w,z:x*v-y*u};
        const d=Math.hypot(n.x,n.y,n.z);
        if (d<.00001) return null;
        return {x:n.x/d,y:n.y/d,z:n.z/d};
    }
    // Profile stations are actual revolving sections: the pitch
    // reveals moving cross-sections, not duplicate shifted sprites.
    function ringMesh(faces, sign, shape, profile, palette, yOffset=0, orientation=Orb.identity()) {
        const r=cap.apertureRadius, camera=Orb.viewFrame(orientation,r);
        const rings=profile.map(([scale,z])=>shape.map(([x,y])=>
            Orb.viewVertex(camera,x*scale,(y*scale+yOffset)*sign,z*sign*r)));
        for (let j=1;j<rings.length;j++) for(let i=0;i<shape.length;i++) {
            const k=(i+1)%shape.length;
            const pts=[rings[j-1][i],rings[j-1][k],rings[j][k],rings[j][i]];
            const n=direction(pts[0],pts[1],pts[2]) || direction(pts[0],pts[2],pts[3]);
            if (!n || n.z<0) continue;
            const light=Math.max(0,-.43*n.x-.58*n.y+.67*n.z);
            // A narrow cool reflection from the surrounding glass, only
            // on upward-lit bevel stations. Keep the low face neutral.
            const spec=Math.pow(light,13)*.125;
            const reflected=j>=4 ? Math.max(0,-n.y)*light*.048 : 0;
            const rgb=palette[Math.min(j-1,palette.length-1)];
            const ink=Qt.rgba(Math.min(1,rgb[0]*(.43+.66*light)+spec),
                Math.min(1,rgb[1]*(.43+.66*light)+spec+reflected*.45),
                Math.min(1,rgb[2]*(.43+.66*light)+spec+reflected),1);
            faces.push({pts,z:pts.reduce((sum,p)=>sum+p.z,0)/4,ink});
        }
    }
    function circle(radius, count=40) {
        return Array.from({length:count},(_,i)=>{
            const a=i/count*Math.PI*2;
            return [radius*Math.cos(a),radius*Math.sin(a)];
        });
    }
    function draw(c,faces) {
        faces.sort((a,b)=>a.z-b.z);
        for (const face of faces) {
            poly(c,face.pts);c.fillStyle=face.ink;c.fill();
            c.strokeStyle=face.ink;c.lineWidth=.46;c.stroke();
        }
    }
    onPaint: {
        const c=getContext("2d"),r=cap.apertureRadius;
        if (!start(c,r)) return;
        const neutral=Orb.identity(), camera=Orb.viewFrame(neutral,r);
        const project=(x,y,depth)=>Orb.viewVertex(camera,x,y,depth*r);
        const rim=cap.projectedOuterRadius;
        const well=c.createRadialGradient(0,0,rim*.62,0,0,rim);
        well.addColorStop(0,Colors.dark);
        well.addColorStop(.77,Colors.dark);
        well.addColorStop(.93,"#412e4f");
        well.addColorStop(1,Colors.dark);
        c.beginPath();c.arc(0,0,rim,0,Math.PI*2);c.fillStyle=well;c.fill();

        // The collar stays put; the inner bevel and screws descend
        // together. As the plunger sinks, more of the recess shows.
        const faces=[], travel=.833-cap.capFaceDepth;
        ringMesh(faces,1,circle(r*.217,36),[
            [.85,.689],[1,.703],[.995,.738],[.944,.764],[.836,.794],[.67,.812],
            [.43,.826],[0,.833]
        ].map(([width,depth])=>[width,depth-travel]),
            [[.15,.12,.20],[.43,.41,.50],[.25,.21,.32],
            [.42,.40,.50],[.54,.53,.65],[.46,.44,.56],[.34,.32,.43]],0,neutral);
        draw(c,faces);
        const screwDepth=cap.capFaceDepth-.047;
        const screwRadius=Math.max(.7,project(r*.013,0,screwDepth).x);
        for(let i=0;i<3;i++) {
            const a=cap.fixedCapPhase+i*Math.PI*2/3-Math.PI/2;
            const p=project(Math.cos(a)*r*.150,Math.sin(a)*r*.150,screwDepth);
            c.beginPath();c.arc(p.x,p.y,screwRadius,0,Math.PI*2);
            c.fillStyle="#21192b";c.fill();
            c.strokeStyle=Qt.alpha(cap.capInk,.45);c.lineWidth=.55;c.stroke();
        }
    }
}
