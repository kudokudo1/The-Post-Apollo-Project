.pragma library
.import "SoulSparseRegionPolicy.js" as Sparse
// Selected-layer readback is a bounded binary mask. Opacity includes every
// nonzero alpha pixel; brightness uses alpha-weighted dark coverage (white
// contributes zero). No soft selection claim: current owner stores runs.
var TILE=512
var MAX_TILES=128
function capacity(w,h){
    return Sparse.dimensions(w,h)&&w*h<=Sparse.MAX_SAMPLED_PIXELS&&
        Math.ceil(w/TILE)*Math.ceil(h/TILE)<=MAX_TILES;
}
function start(w,h,mode){
    if(!capacity(w,h)||!["opacity","brightness"].includes(mode))return {state:"refused",reason:"LAYER SELECTION SAMPLE LIMIT // 16,777,216 PIXELS / 128 TILES"};
    return {state:"sampling",mode,w,h,x:0,y:0,pending:null,rows:{},pixels:0,runCount:0,tiles:0};
}
function refuse(j,reason){j.state="refused";j.reason=reason;j.pending=null;j.rows={};return false;}
function next(j){
    if(j.state!=="sampling"||j.pending)return null;
    const tile={x:j.x,y:j.y,width:Math.min(TILE,j.w-j.x),height:Math.min(TILE,j.h-j.y)};
    j.pending=tile;return tile;
}
function match(rgba,i,mode){
    const a=rgba[i+3];if(a<=0)return false;
    if(mode==="opacity")return true;
    // Rec.709 luma in the native rendered sRGB byte domain.
    const light=.2126*rgba[i]+.7152*rgba[i+1]+.0722*rgba[i+2];
    return Math.round((255-light)*a/255)>0;
}
function accept(j,tile,rgba){
    if(j.state!=="sampling"||!j.pending||!tile||["x","y","width","height"].some(k=>j.pending[k]!==tile[k])||
        !rgba||rgba.length!==tile.width*tile.height*4)return refuse(j,"LAYER SELECTION SAMPLE RECEIPT MISMATCH");
    for(let y=0;y<tile.height;y++){
        const absY=tile.y+y;
        let x=0;
        while(x<tile.width){
            if(!match(rgba,(y*tile.width+x)*4,j.mode)){x++;continue;}
            const first=x;
            while(x<tile.width&&match(rgba,(y*tile.width+x)*4,j.mode))x++;
            const w=x-first,absX=tile.x+first;let line=j.rows[absY];
            if(!line)line=j.rows[absY]=[];
            const tail=line[line.length-1];
            if(tail&&tail.x+tail.w===absX)tail.w+=w;
            else{line.push({x:absX,y:absY,w});j.runCount++;}
            j.pixels+=w;if(j.runCount>Sparse.MAX_RUNS||j.pixels>Sparse.MAX_SELECTED_PIXELS)return refuse(j,"LAYER SELECTION COMPLEXITY LIMIT // NO PARTIAL MASK");
        }
    }
    j.pending=null;j.tiles++;j.x+=tile.width;
    if(j.x>=j.w){j.x=0;j.y+=tile.height;}
    if(j.y>=j.h)j.state="complete";
    return true;
}
function result(j){
    if(j.state!=="complete")return {ok:false,reason:j.reason??"LAYER SELECTION INCOMPLETE"};
    const runs=[];
    for(const y of Object.keys(j.rows).map(Number).sort((a,b)=>a-b))for(const r of j.rows[y])runs.push(r);
    return Sparse.combine(j.w,j.h,[],runs,"replace");
}
function cancel(j){if(!j)return;j.state="cancelled";j.rows={};j.pending=null;}
