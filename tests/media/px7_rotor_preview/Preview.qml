import QtQuick
import "Geometry.js" as Geometry

Rectangle {
    id: scene
    width: 400; height: 400; color: "#252032"
    property var orientation: Geometry.identity()
    readonly property real radius: Math.min(width,height)*.37
    onOrientationChanged: paint.requestPaint()
    Canvas {
        id: paint
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c=getContext("2d"), r=scene.radius, q=scene.orientation;
            c.reset();
            c.translate(width/2,height/2);
            c.fillStyle="#0e0914"; c.strokeStyle="#695972"; c.lineWidth=5;
            c.beginPath(); c.arc(0,0,r,0,2*Math.PI); c.fill(); c.stroke();
            c.save(); c.clip();
            const members=[];
            function contour(z, size, reverse) {
                const points=[];
                for(let i=0;i<=64;i++){
                    const t=i/64*Math.PI*2;
                    points.push(Geometry.point(q,r*size*Math.cos(t)*(reverse?-1:1),r*size*Math.sin(t),r*z));
                }
                c.beginPath(); c.moveTo(points[0].x,points[0].y);
                for(const p of points)c.lineTo(p.x,p.y);
                c.closePath();
            }
            function marker(x,y,z,ink,small) {
                const p=Geometry.point(q,x*r,y*r,z*r);
                c.beginPath(); c.arc(p.x,p.y,r*small,0,Math.PI*2); c.fillStyle=ink; c.fill();
            }
            function plate(z,size,ink,stroke) {
                members.push({depth:Geometry.point(q,0,0,z).z,draw:()=>{
                    contour(z,size,z<0); c.fillStyle=ink; c.fill(); c.strokeStyle=stroke; c.stroke();
                }});
            }
            // Exposed rotor thickness stays visible edge-on. The socket
            // behind and outside this band never moves with the rotor.
            for(let i=0;i<48;i++){
                const a=i/48*2*Math.PI,b=(i+1)/48*2*Math.PI;
                const pts=[[a,-.27],[b,-.27],[b,.27],[a,.27]]
                  .map(t=>Geometry.point(q,r*.86*Math.cos(t[0]),r*.86*Math.sin(t[0]),r*t[1]));
                const depth=pts.reduce((v,p)=>v+p.z,0)/4;
                members.push({depth,draw:()=>{
                    c.beginPath(); c.moveTo(pts[0].x,pts[0].y);
                    for(const p of pts)c.lineTo(p.x,p.y);
                    c.closePath(); c.fillStyle=i%3?"#494253":"#71647d";c.fill();
                }});
            }
            if(Geometry.face(q,1).visible){
                plate(.27,.86,"#21192e","#725b7d");
                plate(.32,.65,"#51465e","#b29cb9");
                members.push({depth:Geometry.point(q,0,0,.36).z,draw:()=>{
                    marker(0,0,.42,"#d7c4d4",.074);
                    marker(-.27,-.25,.36,"#edcc8a",.033);
                }});
                plate(.40,.82,"#32adcc28","#69c9e3");
            }
            if(Geometry.face(q,-1).visible){
                plate(-.27,.86,"#34243f","#af78a8");
                members.push({depth:Geometry.point(q,0,0,-.36).z,draw:()=>{
                    for(const x of [-.24,.24]) marker(x,-.10,-.36,"#e7adca",.11);
                    marker(0,.22,-.40,"#aa90b0",.058);
                }});
            }
            for(const item of members.sort((a,b)=>a.depth-b.depth))item.draw();
            c.restore();
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        property point previous
        onPressed: m=>{
            if(Math.hypot(m.x-width/2,m.y-height/2)>scene.radius){m.accepted=false; return;}
            previous=Qt.point(m.x,m.y);
        }
        onPositionChanged: m=>{
            if(!pressed)return;
            scene.orientation=Geometry.drag(scene.orientation,m.x-previous.x,m.y-previous.y,scene.radius);
            previous=Qt.point(m.x,m.y);
        }
    }
}
