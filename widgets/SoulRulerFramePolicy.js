.pragma library
// Actual independent finite board-space ruler and frame guides, not artwork.
function isLayer(l){return l?.storageType==="ruler-frame";}
function valid(v){
    return !!v&&Object.keys(v).sort().join(",")==="kind,points,snap,version"&&v.version===1&&["ruler","frame"].includes(v.kind)&&typeof v.snap==="boolean"&&
        Array.isArray(v.points)&&v.points.length===2&&v.points.every(p=>Array.isArray(p)&&p.length===2&&p.every(x=>Number.isFinite(x)&&x>=-1000000&&x<=1000000))&&
        (v.kind==="ruler"?Math.hypot(v.points[1][0]-v.points[0][0],v.points[1][1]-v.points[0][1])>=2:
            Math.abs(v.points[1][0]-v.points[0][0])>=2&&Math.abs(v.points[1][1]-v.points[0][1])>=2);
}
function validBoard(layers){
    return Array.isArray(layers)&&layers.filter(l=>isLayer(l)&&l.rulerFrame?.snap===true).length<=1&&layers.every(l=>isLayer(l)?
        valid(l.rulerFrame)&&Array.isArray(l.content)&&l.content.length===0&&(l.blendMode??"normal")==="normal"&&!l.referenceLayer&&!l.protectAlpha&&
        !["clipBaseId","mask","layerStyle","linkGroupId","coverageTint","halftoneRecipe","adjustment","perspective3d"].some(k=>k in l):!("rulerFrame" in l));
}
function seed(kind,w,h){
    const p={version:1,kind:kind,points:[[Math.round(w*.2),Math.round(h*.25)],[Math.round(w*.8),Math.round(h*.75)]],snap:false};
    return valid(p)?p:null;
}
function segments(v){
    if(!valid(v))return [];
    const [a,b]=v.points;if(v.kind==="ruler")return [[a,b]];
    const c=[b[0],a[1]],d=[a[0],b[1]];
    return [[a,c],[c,b],[b,d],[d,a]];
}
function pointEdit(v,index,x,y){
    if(!valid(v)||![0,1].includes(index)||![x,y].every(Number.isFinite))return null;
    const p=v.points.map(q=>q.slice());p[index]=[Math.round(x*100)/100,Math.round(y*100)/100];
    const next=Object.assign({},v,{points:p});return valid(next)?next:null;
}
// Clamp the actual finite segment to the document, then use the nearest edge
// at stroke press for the entire stroke. This is compatible with the existing
// Snap.projectPath line context; no second projection implementation in UI.
function context(v,p,w,h){
    if(!valid(v)||!v.snap||!Array.isArray(p)||p.length!==2||![p[0],p[1],w,h].every(Number.isFinite)||w<=0||h<=0)return null;
    let best=null,error=Infinity;
    for(const seg of segments(v)){
        const a=seg[0],b=seg[1],delta=[b[0]-a[0],b[1]-a[1]],length=Math.hypot(...delta),d=delta.map(x=>x/length);
        let lo=0,hi=length;
        for(let i=0;i<2;i++){
            const max=i===0?w:h;
            if(Math.abs(d[i])<1e-9){if(a[i]<0||a[i]>max){lo=1;hi=0;break;}continue;}
            const t0=-a[i]/d[i],t1=(max-a[i])/d[i];lo=Math.max(lo,Math.min(t0,t1));hi=Math.min(hi,Math.max(t0,t1));
        }
        if(lo>hi)continue;
        const t=Math.max(lo,Math.min(hi,(p[0]-a[0])*d[0]+(p[1]-a[1])*d[1])),q=[a[0]+t*d[0],a[1]+t*d[1]],dist=Math.hypot(p[0]-q[0],p[1]-q[1]);
        if(dist<error){error=dist;best={mode:12,w:w,h:h,line:{o:a.slice(),d:d,bounds:[lo,hi]},point:q,raw:p.slice()};}
    }
    return best;
}
