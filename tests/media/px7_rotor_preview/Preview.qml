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
                c.beginPath();
                for(let i=0;i<=24;i++){
                    const t=i/24*Math.PI*2;
                    const p=Geometry.point(q,r*(x+small*Math.cos(t)),r*(y+small*Math.sin(t)),r*z);
                    if(i===0)c.moveTo(p.x,p.y);else c.lineTo(p.x,p.y);
                }
                c.closePath(); c.fillStyle=ink; c.fill();
            }
            function plate(z,size,ink,stroke) {
                members.push({depth:Geometry.point(q,0,0,z).z,draw:()=>{
                    contour(z,size,z<0); c.fillStyle=ink; c.fill(); c.strokeStyle=stroke; c.stroke();
                }});
            }
            // Real curved shell. The data faces sit deeper and smaller
            // inside it: this rim is not a stack of projected screen planes.
            const shell=.94, rows=24, columns=48;
            function skinAt(lat,lon) {
                const v=Geometry.skin(lat,lon);
                return Geometry.point(q,v.x*shell*r,v.y*shell*r,v.z*shell*r);
            }
            for(let j=0;j<rows;j++){
                const l0=(j/rows-.5)*Math.PI, l1=((j+1)/rows-.5)*Math.PI;
                const lat=(l0+l1)/2;
                for(let i=0;i<columns;i++){
                    const a=i/columns*2*Math.PI,b=(i+1)/columns*2*Math.PI;
                    const v=Geometry.skin(lat,(a+b)/2);
                    const n=Geometry.point(q,v.x,v.y,v.z);
                    if(n.z<=0)continue; // the socket conceals the far skin
                    const pts=[skinAt(l0,a),skinAt(l0,b),skinAt(l1,b),skinAt(l1,a)];
                    const depth=pts.reduce((sum,p)=>sum+p.z,0)/4/r;
                    const rim=Math.abs(v.z)<.20;
                    const light=Math.max(0,-.23*n.x-.58*n.y+.72*n.z);
                    const shine=Math.pow(light,6);
                    const faceInk=rim
                        ? Qt.rgba(.19+.23*light,.15+.22*light,.24+.24*light,1)
                        : v.z>0 ? Qt.rgba(.26+.10*light,.55+.20*light,.65+.20*light,.14+.32*shine)
                            : Qt.rgba(.46+.18*light,.27+.14*light,.40+.17*light,.13+.25*shine);
                    members.push({depth,draw:()=>{
                        c.beginPath(); c.moveTo(pts[0].x,pts[0].y);
                        for(const p of pts)c.lineTo(p.x,p.y);
                        c.closePath();
                        c.fillStyle=faceInk; c.fill();
                        c.lineWidth=.55; c.strokeStyle=faceInk; c.stroke();
                    }});
                }
            }
            if(Geometry.face(q,1).visible){
                plate(.27,.77,"#21192e","#725b7d");
                plate(.32,.65,"#51465e","#b29cb9");
                members.push({depth:Geometry.point(q,0,0,.36).z,draw:()=>{
                    marker(0,0,.42,"#d7c4d4",.074);
                    marker(-.27,-.25,.36,"#edcc8a",.033);
                }});
            }
            if(Geometry.face(q,-1).visible){
                plate(-.27,.77,"#34243f","#af78a8");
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
