.pragma library

// Four explicitly captured points. Coordinates are normalized in the
// selected output's logical orientation, not in global desktop pixels.
// Fit affine transform by normal equations, then reject excess residual.
function validPoint(p) {
    return p && Number.isFinite(p.x) && Number.isFinite(p.y)
        && p.x>=-0.25 && p.x<=1.25 && p.y>=-0.25 && p.y<=1.25;
}
function solve3(m, v) {
    const a=m.map((row,i)=>row.concat([v[i]]));
    for(let c=0;c<3;c++){
        let pivot=c;
        for(let j=c+1;j<3;j++)if(Math.abs(a[j][c])>Math.abs(a[pivot][c]))pivot=j;
        if(Math.abs(a[pivot][c])<1e-7)return null;
        const swap=a[c];a[c]=a[pivot];a[pivot]=swap;
        const d=a[c][c];for(let j=c;j<4;j++)a[c][j]/=d;
        for(let i=0;i<3;i++)if(i!==c){const f=a[i][c];for(let j=c;j<4;j++)a[i][j]-=f*a[c][j];}
    }
    return a.map(row=>row[3]);
}
function affine(samples, targets) {
    if(!Array.isArray(samples)||!Array.isArray(targets)||samples.length!==4||targets.length!==4||
        !samples.every(validPoint)||!targets.every(validPoint))return null;
    const m=[[0,0,0],[0,0,0],[0,0,0]], vx=[0,0,0],vy=[0,0,0];
    for(let i=0;i<4;i++){
        const q=[samples[i].x,samples[i].y,1];
        for(let a=0;a<3;a++){vx[a]+=q[a]*targets[i].x;vy[a]+=q[a]*targets[i].y;for(let b=0;b<3;b++)m[a][b]+=q[a]*q[b];}
    }
    const x=solve3(m,vx),y=solve3(m,vy);if(!x||!y)return null;
    const result=x.concat(y);
    if(!validMatrix(result))return null;
    let residual=0;for(let i=0;i<4;i++){const q=project(result,samples[i]);residual=Math.max(residual,Math.hypot(q.x-targets[i].x,q.y-targets[i].y));}
    if(residual>.025)return null;
    return {matrix:result,residual:residual};
}
function validMatrix(m) {
    return Array.isArray(m)&&m.length===6&&m.every(v=>Number.isFinite(v)&&Math.abs(v)<=4)
        &&Math.abs(m[0]*m[4]-m[1]*m[3])>.05;
}
function project(m,p){return {x:m[0]*p.x+m[1]*p.y+m[2],y:m[3]*p.x+m[4]*p.y+m[5]};}
// Observed coordinates already passed through the previous libinput matrix.
// Compose the correction with that baseline; replacing it directly doubles
// or loses prior calibration.
function compose(a,b) {
    if(!validMatrix(a)||!validMatrix(b))return null;
    const m=[a[0]*b[0]+a[1]*b[3],a[0]*b[1]+a[1]*b[4],a[0]*b[2]+a[1]*b[5]+a[2],
             a[3]*b[0]+a[4]*b[3],a[3]*b[1]+a[4]*b[4],a[3]*b[2]+a[4]*b[5]+a[5]];
    return validMatrix(m)?m:null;
}
function targets(){return [{x:.1,y:.1},{x:.9,y:.1},{x:.9,y:.9},{x:.1,y:.9}];}
