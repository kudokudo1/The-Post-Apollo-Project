.pragma library
.import "../components/PhysicalPhotoPrintPolicy.js" as Geometry

// Rigid cassette body: deliberate fine wheel steps, exact indexed axes for
// mechanical seats, and a real rotated grip mask instead of a square proxy.
function next(current,delta){
    if(!Number.isFinite(current)||!Number.isFinite(delta)||!delta)return null;
    let angle=((current+Math.max(-30,Math.min(30,delta/8)))%360+360)%360;
    const nearest=Math.round(angle/90)*90;
    if(Math.abs(angle-nearest)<.75)angle=nearest%360;
    const axis=angle%90===0;
    return {quarterTurns:axis?angle/90:0,offset:axis?0:angle};
}
function extent(w,h,angle){
    const a=angle*Math.PI/180,c=Math.abs(Math.cos(a)),s=Math.abs(Math.sin(a));
    return {width:w*c+h*s,height:w*s+h*c};
}
function rects(w,h,scale,cutouts){
    const rows=[{x:5,y:0,width:Math.max(0,w-10),height:Math.min(4,h)},
        {x:.75,y:4,width:Math.max(0,w-1.5),height:Math.max(0,h-8)},
        {x:5,y:Math.max(0,h-4),width:Math.max(0,w-10),height:Math.min(4,h)}];
    if(cutouts&&scale>0)for(const [x,y,a,b] of [[54,122,4,4],[168,122,4,4],[77,119,6,6],[143,119,6,6]])rows.push({x:x*scale,y:y*scale,width:a*scale,height:b*scale,subtract:true});
    return rows;
}
function bands(w,h,scale,angle,cutouts){
    const box=extent(w,h,angle),rows=rects(w,h,scale,cutouts),out=[];
    for(const r of rows){if(r.width<=0||r.height<=0)continue;
        const face={x:(box.width-w)/2+r.x,y:(box.height-h)/2+r.y,width:r.width,height:r.height,depth:0};
        for(const b of Geometry.rotatedBands(face,box.width,box.height,angle))out.push(Object.assign({},b,{subtract:!!r.subtract}));
    }
    return out;
}
function contains(w,h,scale,angle,cutouts,p){
    const box=extent(w,h,angle),a=angle*Math.PI/180,c=Math.cos(a),s=Math.sin(a),dx=p.x-box.width/2,dy=p.y-box.height/2;
    const x=w/2+dx*c+dy*s,y=h/2-dx*s+dy*c;
    let inside=false;
    for(const r of rects(w,h,scale,cutouts))if(x>=r.x&&x<r.x+r.width&&y>=r.y&&y<r.y+r.height){if(r.subtract)return false;inside=true;}
    return inside;
}
