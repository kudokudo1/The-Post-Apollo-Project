// Disposable preview state for one exact immutable-layer transform. Repeated
// control updates supersede the candidate, not the retained content receipt.
var MAX_STAGES=24;
function matrix(bounds,changes,w,h){
    if(!bounds||![changes.dx,changes.dy,changes.sx,changes.sy,changes.angle,changes.shear].every(Number.isFinite)||changes.sx<10||changes.sx>400||changes.sy<10||changes.sy>400||Math.abs(changes.shear)>150)return null;
    const p=bounds,cx=p.x+p.w/2,cy=p.y+p.h/2,t=changes.angle*Math.PI/180;
    const a=Math.cos(t)*changes.sx/100,b=Math.sin(t)*changes.sx/100,c=Math.cos(t)*changes.shear/100-Math.sin(t)*changes.sy/100,d=Math.sin(t)*changes.shear/100+Math.cos(t)*changes.sy/100,tx=cx+changes.dx-a*cx-c*cy,ty=cy+changes.dy-b*cx-d*cy;
    if([[p.x,p.y],[p.x+p.w,p.y],[p.x+p.w,p.y+p.h],[p.x,p.y+p.h]].some(v=>a*v[0]+c*v[1]+tx<-.00001||b*v[0]+d*v[1]+ty<-.00001||a*v[0]+c*v[1]+tx>w+.00001||b*v[0]+d*v[1]+ty>h+.00001))return null;
    return {a:a,b:b,c:c,d:d,tx:tx,ty:ty};
}
function initial(receipt,serial){return {receipt:receipt,serial:serial,revision:0,requested:0,failedRevision:-1,pending:null,ready:null,values:{dx:0,dy:0,sx:100,sy:100,angle:0,shear:0},matrix:null};}
function identical(q){return q.dx===0&&q.dy===0&&q.sx===100&&q.sy===100&&q.angle===0&&q.shear===0;}
function update(state,changes){
    const values=Object.assign({},state.values,changes),next=matrix(state.receipt.bounds,values,state.receipt.width,state.receipt.height);
    if(!next)return null;
    if(JSON.stringify(values)===JSON.stringify(state.values))return state;
    if(state.requested>=MAX_STAGES)return null;
    return Object.assign({},state,{values:values,matrix:identical(values)?null:next,revision:state.revision+1,ready:null});
}
function stage(state){
    if(!state||!state.matrix||state.pending||state.ready||state.failedRevision===state.revision||state.requested>=MAX_STAGES)return null;
    const pending={serial:state.serial,revision:state.revision};
    return Object.assign({},state,{pending:pending,requested:state.requested+1});
}
function accept(state,serial,revision,result,valid){
    if(!state?.pending||state.serial!==serial||state.pending.revision!==revision)return null;
    return Object.assign({},state,{pending:null,failedRevision:state.revision===revision&&!valid?revision:state.failedRevision,ready:state.revision===revision&&valid?result:null});
}
function mayApply(state){return !!state?.matrix&&!state.pending&&!!state.ready;}
if(typeof module!=="undefined")module.exports={matrix,initial,update,stage,accept,mayApply,MAX_STAGES};
