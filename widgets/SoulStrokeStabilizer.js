.pragma library
// One-sample causal stabilization: the old live endpoint becomes an interior
// point only when a new raw sample arrives. Start and current raw endpoint
// remain exact, so releasing never jumps or changes the displayed path.
function valid(strength){return Number.isInteger(strength)&&strength>=0&&strength<=100;}
function supported(tool){return ["pen","pencil","brush","eraser","spray","stamp"].includes(tool);}
function advance(points,point,strength,width){
    if(!valid(strength)||!Array.isArray(points)||!points.length||!Array.isArray(point)||point.length!==2||!point.every(Number.isFinite)||!Number.isFinite(width)||width<1)return null;
    if(!strength||points.length===1)return points.concat([point.slice()]);
    const out=points.slice(),n=out.length,anchor=out[n-2],tail=out[n-1];
    const weight=(2/3)*strength/100,maxCorrection=(16+Math.min(48,width/4))*strength/100;
    // Preserve an evenly sampled straight path; suppress only deviation of
    // the prior raw point from its adjacent observed path.
    let dx=((anchor[0]+point[0])/2-tail[0])*weight,dy=((anchor[1]+point[1])/2-tail[1])*weight,dist=Math.hypot(dx,dy);
    if(dist>maxCorrection&&dist>0){dx*=maxCorrection/dist;dy*=maxCorrection/dist;}
    out[n-1]=[Math.round((tail[0]+dx)*100)/100,Math.round((tail[1]+dy)*100)/100];
    out.push(point.slice());return out;
}
