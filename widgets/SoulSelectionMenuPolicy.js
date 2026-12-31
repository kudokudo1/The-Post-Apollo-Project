.pragma library
.import "SoulSparseRegionPolicy.js" as Sparse
// Binary logical-pixel mask operations. Expand / Contract use one 4-connected
// pixel step; repeating the action is an explicit larger distance.
function refuse(reason){return {ok:false,reason};}
function all(w,h){
    if(!Sparse.dimensions(w,h)||w*h>Sparse.MAX_SELECTED_PIXELS||h>Sparse.MAX_RUNS)
        return refuse("SELECTION PAGE LIMIT // 16,777,216 PIXELS");
    return Sparse.combine(w,h,[],Array.from({length:h},(_,y)=>({x:0,y,w})),"replace");
}
function inverse(w,h,runs){
    const whole=all(w,h);return whole.ok?Sparse.combine(w,h,whole.runs,runs??[],"subtract"):whole;
}
function step(w,h,runs,expand){
    if(!Sparse.validRuns(w,h,runs))return refuse("SELECT PIXELS FIRST");
    if(expand){
        const out=[];
        for(const r of runs){
            if(r.y>0)out.push({x:r.x,y:r.y-1,w:r.w});
            out.push({x:Math.max(0,r.x-1),y:r.y,w:Math.min(w,r.x+r.w+1)-Math.max(0,r.x-1)});
            if(r.y+1<h)out.push({x:r.x,y:r.y+1,w:r.w});
        }
        out.sort((a,b)=>a.y-b.y||a.x-b.x);
        const merged=[];
        for(const r of out){
            const p=merged[merged.length-1];
            if(p&&p.y===r.y&&p.x+p.w>=r.x)p.w=Math.max(p.x+p.w,r.x+r.w)-p.x;
            else merged.push(r);
            if(merged.length>Sparse.MAX_RUNS)return refuse("SELECTION COMPLEXITY LIMIT");
        }
        return Sparse.combine(w,h,[],merged,"replace");
    }
    const horizontal=runs.filter(r=>r.w>2).map(r=>({x:r.x+1,y:r.y,w:r.w-2}));
    const above=runs.filter(r=>r.y+1<h).map(r=>({x:r.x,y:r.y+1,w:r.w}));
    const below=runs.filter(r=>r.y>0).map(r=>({x:r.x,y:r.y-1,w:r.w}));
    const a=Sparse.combine(w,h,horizontal,above,"intersect");
    return a.ok?Sparse.combine(w,h,a.runs,below,"intersect"):a;
}
function border(w,h,runs){
    const eroded=step(w,h,runs,false);
    return eroded.ok?Sparse.combine(w,h,runs,eroded.runs,"subtract"):eroded;
}
