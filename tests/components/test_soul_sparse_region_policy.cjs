const assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
function policy(name){
    const context=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(root,"widgets",name),"utf8").replace(/^\.pragma library\s*/,""),context);
    return context;
}
const P=policy("SoulSparseRegionPolicy.js"),old=policy("SoulRegionPolicy.js");
const json=v=>JSON.parse(JSON.stringify(v));
function job(w,h,x,y,t,contiguous,sample,opts){
    const j=P.beginWand(w,h,x,y,t,contiguous,opts);
    let n=0;
    while(j.state==="sampling"){
        const r=P.nextTile(j);
        if(!r){assert.notEqual(j.state,"sampling");break;}
        assert.equal(P.nextTile(j),null);
        const a=sample(r);P.acceptTile(j,r,a);n++;
        assert(n<=P.MAX_TILES);
        if(j.state==="sampling")assert.equal(P.result(j).ok,false);
    }
    return {job:j,result:json(P.result(j)),tiles:n};
}
function sample(rect,color){
    const a=new Uint8Array(rect.width*rect.height*4);
    for(let y=0;y<rect.height;y++)for(let x=0;x<rect.width;x++)a.set(color(rect.x+x,rect.y+y),(y*rect.width+x)*4);
    return a;
}
const rng=(()=>{let state=17;return n=>((state=(Math.imul(state,1664525)+1013904223)>>>0)%n);})();
for(let k=0;k<18;k++){
    const w=12+rng(14),h=10+rng(12),x=rng(w),y=rng(h),tol=rng(70);
    const colors=[[255,0,0,255],[0,255,0,255],[40,80,120,0],[90,20,30,0],[123,20,30,128],[140,20,30,128]];
    const a=sample({x:0,y:0,width:w,height:h},()=>colors[rng(colors.length)]);
    for(const contiguous of [true,false]){
        const expected=json(contiguous?old.flood(a,w,h,x,y,tol):old.globalMatch(a,w,h,x,y,tol));
        const actual=job(w,h,x,y,tol,contiguous,()=>a).result;
        assert.deepEqual(actual,expected);
    }
}
const A=2480,B=3508;
const rectangle=P.lasso(A,B,[[10,10],[2470,10],[2470,3490],[10,3490]]);
assert(rectangle.ok&&rectangle.runs.length===3480&&rectangle.pixels===2460*3480);
assert(P.validRuns(A,B,rectangle.runs));
assert(P.contains(rectangle.runs,10,10)&&!P.contains(rectangle.runs,9,10));
const extremelySparse=P.lasso(1000000,1000000,[[900000,900000],[900020,900000],[900020,900013],[900000,900013]]);
assert(extremelySparse.ok&&extremelySparse.pixels===260&&extremelySparse.runs[0].y===900000);
const cut=P.lasso(A,B,[[100,100],[200,100],[200,200],[100,200]]);
assert.equal(P.combine(A,B,rectangle.runs,cut.runs,"subtract").pixels,rectangle.pixels-10000);
assert.equal(P.combine(A,B,rectangle.runs,cut.runs,"intersect").pixels,10000);
assert.equal(P.combine(A,B,rectangle.runs,cut.runs,"add").pixels,rectangle.pixels);
assert.deepEqual(json(P.combine(A,B,cut.runs,cut.runs,"subtract")),{ok:true,runs:[],pixels:0,bounds:null});
assert(!P.lasso(1000000,1000000,[[0,0],[10,0],[10,100000],[0,100000]]).ok);
assert(!P.validRuns(100,100,[{x:1,y:0,w:4},{x:5,y:0,w:1}]));
// A sparse four-connected U crosses multiple tile seams; a disconnected
// same-color island and diagonal point are excluded in contiguous mode.
function color(x,y){
    if((y===250&&x>=240&&x<=530)||(x===530&&y>=250&&y<=520)||(y===520&&x>=10&&x<=530)||(x===10&&y>=260&&y<=520)
       ||(x===11&&y===259)||(x>=600&&x<605&&y>=700&&y<705))return [255,0,0,255];
    return [0,0,255,255];
}
const c=job(750,800,255,250,0,true,r=>sample(r,color));
const g=job(750,800,255,250,0,false,r=>sample(r,color));
assert(c.result.ok&&g.result.ok&&c.tiles>1&&c.tiles<g.tiles);
assert(P.contains(c.result.runs,10,260)&&P.contains(c.result.runs,530,520));
assert(!P.contains(c.result.runs,11,259)&&!P.contains(c.result.runs,603,703));
assert(P.contains(g.result.runs,11,259)&&P.contains(g.result.runs,603,703));
assert.equal(g.result.pixels-c.result.pixels,26);
assert(c.job.tiles.size===0&&g.job.tiles.size===0&&c.job.rawRuns.length===0&&g.job.rawRuns.length===0);
// Realistic A4 full-coverage matching uses bounded 256 tiles and canonical
// merged rows, not a page allocation. RGBA arrays are one tile each.
const full=job(A,B,512,512,0,false,r=>{
    const a=new Uint8Array(r.width*r.height*4);a.fill(255);return a;
});
assert(full.result.ok&&full.result.pixels===A*B&&full.result.runs.length===B);
assert(full.tiles===Math.ceil(A/256)*Math.ceil(B/256));
const fullContiguous=job(A,B,512,512,0,true,r=>{
    const a=new Uint8Array(r.width*r.height*4);a.fill(255);return a;
});
assert.deepEqual(fullContiguous.result,full.result);
assert(fullContiguous.job.tiles.size===0);
// No result on partial sampling, malformed receipt, cancellation or cap.
let j=P.beginWand(900,900,255,255,0,true,{maxTiles:1});
let r=P.nextTile(j);
assert.equal(P.result(j).ok,false);
P.acceptTile(j,r,sample(r,()=>[255,255,255,255]));
assert.equal(j.state,"refused");assert(!P.result(j).ok&&j.tiles.size===0);
j=P.beginWand(300,300,20,20,0,true);r=P.nextTile(j);
P.acceptTile(j,{...r,x:1},new Uint8Array(r.width*r.height*4));
assert.equal(j.reason,"REGION_STALE_TILE");assert(!P.result(j).ok);
j=P.beginWand(300,300,20,20,0,true);r=P.nextTile(j);
P.acceptTile(j,r,[1,2,3]);assert.equal(j.reason,"REGION_INVALID_RGBA");
j=P.beginWand(300,300,20,20,0,true);assert(P.cancel(j)&&!P.result(j).ok&&j.tiles.size===0);
assert.equal(P.beginWand(1000000,1000000,0,0,0,false).reason,"REGION_TILE_LIMIT");
assert(!P.beginWand(300,300,0,0,0,true,{maxTiles:P.MAX_TILES+1}).cap);
console.log("SOUL_SPARSE_REGION_PASS exact legacy comparisons, absolute A4/million-coordinate lasso and algebra, tile-seam four-connected and global masks, A4 full 8.7M matching, bounded refusal and cancellation");
