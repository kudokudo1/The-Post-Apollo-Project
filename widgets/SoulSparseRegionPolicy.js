.pragma library

// Apollo Engine sparse absolute row-run selection. No viewport coordinates,
// I/O, full-board bitmap, or retained source RGBA. The owner supplies exact
// bounded logical-tile samples asynchronously and owns artwork custody.
var MAX_SIDE=1000000
var TILE_SIZE=256
var MAX_SAMPLED_PIXELS=16777216
var MAX_SELECTED_PIXELS=16777216
var MAX_TILES=512
var MAX_RUNS=32768
var MAX_RAW_RUNS=131072
var MAX_VERTICES=256
var MAX_SCAN_ROWS=32768

function refuse(reason){return {ok:false,reason:reason};}
function dimensions(width,height){
    return Number.isInteger(width)&&Number.isInteger(height)&&width>=1&&height>=1&&width<=MAX_SIDE&&height<=MAX_SIDE;
}
function limits(options){
    const o=options??{};
    if(typeof o!=="object"||Array.isArray(o))return null;
    const maxima={maxSampledPixels:MAX_SAMPLED_PIXELS,maxSelectedPixels:MAX_SELECTED_PIXELS,maxTiles:MAX_TILES,
        maxRuns:MAX_RUNS,maxRawRuns:MAX_RAW_RUNS,maxScanRows:MAX_SCAN_ROWS};
    const out={tileSize:o.tileSize??TILE_SIZE};
    if(![128,256,512].includes(out.tileSize)||Object.keys(o).some(k=>k!=="tileSize"&&!Object.prototype.hasOwnProperty.call(maxima,k)))return null;
    for(const k of Object.keys(maxima)){
        out[k]=o[k]??maxima[k];
        if(!Number.isInteger(out[k])||out[k]<1||out[k]>maxima[k])return null;
    }
    return out;
}
function validRuns(width,height,runs,options){
    const cap=limits(options);
    if(!cap||!dimensions(width,height)||!Array.isArray(runs)||!runs.length||runs.length>cap.maxRuns)return false;
    let lastY=-1,lastEnd=-1,pixels=0;
    for(const r of runs){
        if(!r||Object.keys(r).sort().join(",")!=="w,x,y"||!Number.isInteger(r.x)||!Number.isInteger(r.y)
            ||!Number.isInteger(r.w)||r.x<0||r.y<0||r.y>=height||r.w<1||r.x+r.w>width
            ||r.y<lastY||(r.y===lastY&&r.x<=lastEnd))return false;
        lastY=r.y;lastEnd=r.x+r.w;pixels+=r.w;
        if(pixels>cap.maxSelectedPixels)return false;
    }
    return true;
}
function finish(width,height,runs,cap,allowEmpty=false){
    if(!runs.length)return allowEmpty?{ok:true,runs:[],pixels:0,bounds:null}:refuse("EMPTY_REGION");
    if(!validRuns(width,height,runs,cap))return refuse("REGION_COMPLEXITY_LIMIT");
    let x0=width,y0=height,x1=0,y1=0,pixels=0;
    for(const r of runs){x0=Math.min(x0,r.x);y0=Math.min(y0,r.y);x1=Math.max(x1,r.x+r.w);y1=Math.max(y1,r.y+1);pixels+=r.w;}
    return {ok:true,runs:runs,pixels:pixels,bounds:{x:x0,y:y0,w:x1-x0,h:y1-y0}};
}
function append(runs,y,x,end,maxRuns){
    if(end<=x)return true;
    const last=runs.length?runs[runs.length-1]:null;
    if(last&&last.y===y&&last.x+last.w>=x){last.w=Math.max(last.x+last.w,end)-last.x;return true;}
    if(runs.length>=maxRuns)return false;
    runs.push({x:x,y:y,w:end-x});return true;
}
function lasso(width,height,points,options){
    const cap=limits(options);
    if(!cap||!dimensions(width,height))return refuse("REGION_BOARD_LIMIT");
    if(!Array.isArray(points)||points.length<3||points.length>MAX_VERTICES)return refuse("REGION_INVALID_POLYGON");
    let minY=height,maxY=0;
    for(const p of points){
        if(!Array.isArray(p)||p.length!==2||!Number.isFinite(p[0])||!Number.isFinite(p[1])
            ||p[0]<0||p[0]>width||p[1]<0||p[1]>height)return refuse("REGION_INVALID_POLYGON");
        minY=Math.min(minY,p[1]);maxY=Math.max(maxY,p[1]);
    }
    const start=Math.max(0,Math.ceil(minY-.5)),end=Math.min(height,Math.ceil(maxY-.5));
    if(end-start>cap.maxScanRows)return refuse("REGION_SCAN_LIMIT");
    const runs=[];let pixels=0;
    for(let y=start;y<end;y++){
        const py=y+.5,xs=[];
        for(let j=0,k=points.length-1;j<points.length;k=j++){
            const a=points[k],b=points[j];
            if((a[1]<=py&&b[1]>py)||(b[1]<=py&&a[1]>py))xs.push(a[0]+(py-a[1])*(b[0]-a[0])/(b[1]-a[1]));
        }
        xs.sort((a,b)=>a-b);
        for(let q=0;q+1<xs.length;q+=2){
            const x0=Math.max(0,Math.ceil(xs[q]-.5)),x1=Math.min(width,Math.ceil(xs[q+1]-.5));
            if(x1<=x0)continue;
            pixels+=x1-x0;
            if(pixels>cap.maxSelectedPixels||!append(runs,y,x0,x1,cap.maxRuns))return refuse("REGION_COMPLEXITY_LIMIT");
        }
    }
    return finish(width,height,runs,cap);
}
// Closed Figure-family geometry, expressed in logical art coordinates.
function selectionShapeValid(shape){
    return !!shape&&["rectangle","ellipse","triangle","polygon","star"].includes(shape.mode)&&
        Number.isInteger(shape.sides)&&shape.sides>=3&&shape.sides<=64&&
        Number.isInteger(shape.starPoints)&&shape.starPoints>=3&&shape.starPoints<=32&&
        Number.isInteger(shape.inner)&&shape.inner>=10&&shape.inner<=95;
}
function selectionShapeBounds(start,end){
    if(![start,end].every(p=>Array.isArray(p)&&p.length===2&&p.every(Number.isFinite)))return null;
    const left=Math.min(start[0],end[0]),right=Math.max(start[0],end[0]),top=Math.min(start[1],end[1]),bottom=Math.max(start[1],end[1]);
    return {left:left,right:right,top:top,bottom:bottom,cx:(left+right)/2,cy:(top+bottom)/2,rx:(right-left)/2,ry:(bottom-top)/2};
}
function selectionShapeOutline(shape,start,end){
    const b=selectionShapeBounds(start,end);if(!b||!selectionShapeValid(shape))return [];
    if(shape.mode==="rectangle")return [[b.left,b.top],[b.right,b.top],[b.right,b.bottom],[b.left,b.bottom]];
    const n=shape.mode==="ellipse"?128:shape.mode==="triangle"?3:shape.mode==="polygon"?shape.sides:shape.starPoints*2;
    const points=[];
    for(let i=0;i<n;i++){
        const a=-Math.PI/2+i*Math.PI*2/n,ratio=shape.mode==="star"&&i%2?shape.inner/100:1;
        points.push([Math.max(b.left,Math.min(b.right,b.cx+Math.cos(a)*b.rx*ratio)),Math.max(b.top,Math.min(b.bottom,b.cy+Math.sin(a)*b.ry*ratio))]);
    }
    return points;
}
function shapeSelection(width,height,shape,start,end,options){
    const cap=limits(options),b=selectionShapeBounds(start,end);
    if(!cap||!dimensions(width,height))return refuse("REGION_BOARD_LIMIT");
    if(!selectionShapeValid(shape)||!b||b.left<0||b.top<0||b.right>width||b.bottom>height)return refuse("REGION_INVALID_SHAPE");
    if(b.rx<=0||b.ry<=0)return refuse("EMPTY_REGION");
    if(shape.mode!=="ellipse")return lasso(width,height,selectionShapeOutline(shape,start,end),options);
    // Analytic ellipse, pixel centers, no raster allocation or polygon
    // approximation when committing the mask. Same bounded sparse row owner.
    const first=Math.max(0,Math.ceil(b.top-.5)),last=Math.min(height,Math.ceil(b.bottom-.5));
    if(last-first>cap.maxScanRows)return refuse("REGION_SCAN_LIMIT");
    const runs=[];let pixels=0;
    for(let y=first;y<last;y++){
        const dy=(y+.5-b.cy)/b.ry,half=b.rx*Math.sqrt(Math.max(0,1-dy*dy));
        const x0=Math.max(0,Math.ceil(b.cx-half-.5)),x1=Math.min(width,Math.ceil(b.cx+half-.5));
        if(x1<=x0)continue;
        pixels+=x1-x0;
        if(pixels>cap.maxSelectedPixels||!append(runs,y,x0,x1,cap.maxRuns))return refuse("REGION_COMPLEXITY_LIMIT");
    }
    return finish(width,height,runs,cap);
}
function contains(runs,x,y){
    if(!Array.isArray(runs)||!Number.isFinite(x)||!Number.isFinite(y)||x<0||y<0)return false;
    const row=Math.floor(y),col=Math.floor(x);let lo=0,hi=runs.length-1;
    while(lo<=hi){
        const mid=(lo+hi)>>1,r=runs[mid];
        if(r.y<row||(r.y===row&&r.x+r.w<=col))lo=mid+1;
        else if(r.y>row||(r.y===row&&r.x>col))hi=mid-1;
        else return true;
    }
    return false;
}
// Per-row interval sweep. No pixel allocation and no iteration over
// untouched logical rows/columns, even for million-unit documents.
function combine(width,height,existing,incoming,operation,options){
    const cap=limits(options);
    if(!cap||!dimensions(width,height))return refuse("REGION_BOARD_LIMIT");
    if(!["replace","add","subtract","intersect"].includes(operation))return refuse("REGION_INVALID_OPERATION");
    if(!Array.isArray(existing)||!Array.isArray(incoming)||(existing.length&&!validRuns(width,height,existing,cap))
        ||(incoming.length&&!validRuns(width,height,incoming,cap)))return refuse("REGION_INVALID_RUNS");
    if(operation==="replace")return finish(width,height,incoming.map(r=>({x:r.x,y:r.y,w:r.w})),cap,true);
    function selected(mask){return operation==="add"?mask!==0:operation==="subtract"?mask===1:mask===3;}
    const out=[];let i=0,j=0,pixels=0;
    while(i<existing.length||j<incoming.length){
        const y=Math.min(i<existing.length?existing[i].y:Infinity,j<incoming.length?incoming[j].y:Infinity),events=[];
        while(i<existing.length&&existing[i].y===y){const r=existing[i++];events.push([r.x,1],[r.x+r.w,1]);}
        while(j<incoming.length&&incoming[j].y===y){const r=incoming[j++];events.push([r.x,2],[r.x+r.w,2]);}
        events.sort((a,b)=>a[0]-b[0]);
        let previous=events[0][0],mask=0,k=0;
        while(k<events.length){
            const x=events[k][0];
            if(selected(mask)&&x>previous){
                pixels+=x-previous;
                if(pixels>cap.maxSelectedPixels||!append(out,y,previous,x,cap.maxRuns))return refuse("REGION_COMPLEXITY_LIMIT");
            }
            while(k<events.length&&events[k][0]===x)mask^=events[k++][1];
            previous=x;
        }
    }
    return finish(width,height,out,cap,true);
}
function status(job){return {ok:job.state==="sampling"||job.state==="complete",state:job.state,reason:job.reason??""};}
function release(job){
    if(job.tiles)job.tiles.clear();
    job.schedule=[];job.activeWork=[];job.pending=null;job.rawRuns=[];
}
function failJob(job,reason){job.state="refused";job.reason=reason;job.final=null;release(job);return status(job);}
function cancel(job){
    if(!job||job.state!=="sampling")return false;
    job.state="cancelled";job.reason="REGION_CANCELLED";job.final=null;release(job);return true;
}
function rectFor(job,tx,ty){
    const x=tx*job.cap.tileSize,y=ty*job.cap.tileSize;
    return {x:x,y:y,width:Math.min(job.cap.tileSize,job.width-x),height:Math.min(job.cap.tileSize,job.height-y)};
}
function tileKey(tx,ty){return tx+":"+ty;}
function scheduleTile(job,tx,ty){
    if(job.state!=="sampling"||tx<0||ty<0||tx>=job.cols||ty>=job.rows)return null;
    const key=tileKey(tx,ty);
    if(job.tiles.has(key))return job.tiles.get(key);
    const rect=rectFor(job,tx,ty),n=rect.width*rect.height;
    if(job.scheduledTiles>=job.cap.maxTiles||job.scheduledPixels+n>job.cap.maxSampledPixels){
        failJob(job,"REGION_TILE_LIMIT");return null;
    }
    const tile={tx:tx,ty:ty,rect:rect,mask:null,seeds:new Set(),queue:[],processing:false};
    job.tiles.set(key,tile);job.schedule.push(tile);job.scheduledTiles++;job.scheduledPixels+=n;
    return tile;
}
function beginWand(width,height,x,y,tolerance,contiguous,options){
    const cap=limits(options);
    const job={state:"sampling",reason:"",final:null,width:width,height:height,seedX:x,seedY:y,tolerance:tolerance,
        contiguous:contiguous,cap:cap,seed:null,tiles:new Map(),schedule:[],cursor:0,pending:null,
        activeWork:[],rawRuns:[],scheduledTiles:0,scheduledPixels:0,sampledTiles:0,sampledPixels:0,
        selectedPixels:0,globalCursor:0};
    if(!cap||!dimensions(width,height)){failJob(job,"REGION_BOARD_LIMIT");return job;}
    if(!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x>=width||y>=height){failJob(job,"REGION_SEED_OUTSIDE");return job;}
    if(!Number.isInteger(tolerance)||tolerance<0||tolerance>255||typeof contiguous!=="boolean"){failJob(job,"REGION_INVALID_TOLERANCE");return job;}
    job.cols=Math.ceil(width/cap.tileSize);job.rows=Math.ceil(height/cap.tileSize);
    job.totalTiles=job.cols*job.rows;
    // Global comparison cannot truthfully finish if the whole logical
    // document is beyond the allowed sample budget. Refuse before reading.
    if(!contiguous&&(width*height>cap.maxSampledPixels||job.totalTiles>cap.maxTiles)){
        failJob(job,"REGION_TILE_LIMIT");return job;
    }
    const tx=Math.floor(x/cap.tileSize),ty=Math.floor(y/cap.tileSize);
    job.seedKey=tileKey(tx,ty);
    const tile=scheduleTile(job,tx,ty);
    if(tile&&contiguous)tile.seeds.add((y-tile.rect.y)*tile.rect.width+x-tile.rect.x);
    return job;
}
function nextTile(job){
    if(!job||job.state!=="sampling"||job.pending)return null;
    if(!job.contiguous&&job.cursor>=job.schedule.length){
        while(job.globalCursor<job.totalTiles){
            const q=job.globalCursor++,tx=q%job.cols,ty=Math.floor(q/job.cols);
            if(tileKey(tx,ty)===job.seedKey)continue;
            if(!scheduleTile(job,tx,ty))return null;
            break;
        }
    }
    if(job.cursor>=job.schedule.length){finishJob(job);return null;}
    const tile=job.schedule[job.cursor++];job.pending=tile;
    return Object.assign({},tile.rect);
}
function sameRect(a,b){
    return a&&b&&Object.keys(a).sort().join(",")==="height,width,x,y"
       &&a.x===b.x&&a.y===b.y&&a.width===b.width&&a.height===b.height;
}
function validBytes(rgba,n){
    if(!rgba||rgba.length!==n)return false;
    for(let i=0;i<n;i++)if(!Number.isInteger(rgba[i])||rgba[i]<0||rgba[i]>255)return false;
    return true;
}
function matches(job,rgba,p){
    const j=p*4,a=rgba[j+3],s=job.seed,t=job.tolerance,limit=t*255;
    return Math.abs(a-s.a)<=t&&Math.abs(rgba[j]*a-s.r)<=limit&&Math.abs(rgba[j+1]*a-s.g)<=limit&&Math.abs(rgba[j+2]*a-s.b)<=limit;
}
function touch(job,tile,index){
    if(!tile||job.state!=="sampling")return;
    if(!tile.mask){tile.seeds.add(index);return;}
    if(tile.mask[index]!==1)return;
    if(job.selectedPixels>=job.cap.maxSelectedPixels){failJob(job,"REGION_SELECTION_LIMIT");return;}
    tile.mask[index]=2;job.selectedPixels++;tile.queue.push(index);
    if(!tile.processing){tile.processing=true;job.activeWork.push(tile);}
}
function outside(job,x,y){
    if(job.state!=="sampling"||x<0||y<0||x>=job.width||y>=job.height)return;
    const tile=scheduleTile(job,Math.floor(x/job.cap.tileSize),Math.floor(y/job.cap.tileSize));
    if(tile)touch(job,tile,(y-tile.rect.y)*tile.rect.width+x-tile.rect.x);
}
function propagate(job){
    // Each admitted tile has one retained byte per sampled pixel, never
    // source RGBA. Frontier crosses all four logical tile boundaries.
    // A tile can receive additional entrants after its first visit.
    for(let t=0;t<job.activeWork.length&&job.state==="sampling";t++){
        const tile=job.activeWork[t],r=tile.rect,w=r.width,h=r.height;
        for(let i=0;i<tile.queue.length&&job.state==="sampling";i++){
            const p=tile.queue[i],col=p%w,row=Math.floor(p/w);
            if(col>0)touch(job,tile,p-1);else outside(job,r.x-1,r.y+row);
            if(col+1<w)touch(job,tile,p+1);else outside(job,r.x+w,r.y+row);
            if(row>0)touch(job,tile,p-w);else outside(job,r.x+col,r.y-1);
            if(row+1<h)touch(job,tile,p+w);else outside(job,r.x+col,r.y+h);
        }
        tile.queue=[];tile.processing=false;
    }
    job.activeWork=[];
}
function collect(job,tile,match){
    const r=tile.rect;
    for(let y=0;y<r.height;y++){
        let x=0;
        while(x<r.width){
            if(!match(y*r.width+x)){x++;continue;}
            const start=x;
            while(x<r.width&&match(y*r.width+x))x++;
            if(job.rawRuns.length>=job.cap.maxRawRuns)return false;
            job.rawRuns.push({x:r.x+start,y:r.y+y,w:x-start});
            if(!job.contiguous){
                job.selectedPixels+=x-start;
                if(job.selectedPixels>job.cap.maxSelectedPixels)return false;
            }
        }
    }
    return true;
}
function finishJob(job){
    if(job.state!=="sampling"||job.pending||job.sampledTiles!==job.scheduledTiles)return status(job);
    if(job.contiguous){
        for(const tile of job.tiles.values()){
            if(!tile.mask||!collect(job,tile,p=>tile.mask[p]===2))return failJob(job,"REGION_COMPLEXITY_LIMIT");
        }
    }else if(job.sampledTiles!==job.totalTiles)return failJob(job,"REGION_INCOMPLETE_SAMPLE");
    job.rawRuns.sort((a,b)=>a.y-b.y||a.x-b.x);
    const canonical=[];
    for(const r of job.rawRuns)if(!append(canonical,r.y,r.x,r.x+r.w,job.cap.maxRuns))return failJob(job,"REGION_COMPLEXITY_LIMIT");
    const final=finish(job.width,job.height,canonical,job.cap);
    if(!final.ok)return failJob(job,final.reason);
    if(final.pixels!==job.selectedPixels)return failJob(job,"REGION_INCONSISTENT_MASK");
    job.final=final;job.state="complete";release(job);return status(job);
}
function acceptTile(job,rect,rgba){
    if(!job||job.state!=="sampling")return job?status(job):{ok:false,state:"refused",reason:"REGION_INVALID_JOB"};
    const tile=job.pending;
    if(!tile||!sameRect(rect,tile.rect))return failJob(job,"REGION_STALE_TILE");
    const n=rect.width*rect.height;
    if(!validBytes(rgba,n*4))return failJob(job,"REGION_INVALID_RGBA");
    if(!job.seed){
        const p=((job.seedY-rect.y)*rect.width+job.seedX-rect.x)*4;
        if(p<0||p+3>=rgba.length)return failJob(job,"REGION_SEED_OUTSIDE");
        const a=rgba[p+3];job.seed={a:a,r:rgba[p]*a,g:rgba[p+1]*a,b:rgba[p+2]*a};
    }
    job.pending=null;job.sampledTiles++;job.sampledPixels+=n;
    if(job.contiguous){
        tile.mask=new Uint8Array(n);
        for(let p=0;p<n;p++)if(matches(job,rgba,p))tile.mask[p]=1;
        for(const p of tile.seeds){touch(job,tile,p);if(job.state!=="sampling")return status(job);}
        tile.seeds.clear();propagate(job);
        if(job.state!=="sampling")return status(job);
        if(job.cursor===job.schedule.length)return finishJob(job);
    }else{
        if(!collect(job,tile,p=>matches(job,rgba,p)))return failJob(job,"REGION_COMPLEXITY_LIMIT");
        // Global matching retains only the raw sparse runs, not a tile mask.
        job.tiles.delete(tileKey(tile.tx,tile.ty));
        if(job.sampledTiles===job.totalTiles)return finishJob(job);
    }
    return status(job);
}
function result(job){
    if(!job||job.state!=="complete"||!job.final)return refuse(job?.reason||"REGION_INCOMPLETE_SAMPLE");
    const r=job.final;
    return {ok:true,runs:r.runs.map(v=>({x:v.x,y:v.y,w:v.w})),pixels:r.pixels,bounds:Object.assign({},r.bounds)};
}
function progress(job){
    if(!job)return {state:"refused"};
    return {state:job.state,reason:job.reason,sampledTiles:job.sampledTiles,sampledPixels:job.sampledPixels,
        scheduledTiles:job.scheduledTiles,scheduledPixels:job.scheduledPixels};
}
