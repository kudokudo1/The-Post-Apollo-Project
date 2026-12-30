.pragma library
.import "SoulRegionPolicy.js" as Region

// Board-space edge coordinates; pixel centers sampled by inverse affine map.
// Straight, unpremultiplied RGBA. Mask membership is independent of alpha;
// selected transparent pixels must survive copy and transform. No paper/guide.
var MAX_WORLD=1000000
function worldDimensions(w,h){return Number.isInteger(w)&&Number.isInteger(h)&&w>=1&&h>=1&&w<=MAX_WORLD&&h<=MAX_WORLD}
function refuse(reason){return {ok:false,reason:reason}}
function boundsOk(p){
    return p && p.version===1 && Region.dimensions(p.width,p.height) &&
        Number.isInteger(p.x)&&Number.isInteger(p.y)&&p.x>=0&&p.y>=0&&
        p.x+p.width<=MAX_WORLD&&p.y+p.height<=MAX_WORLD
}
function validPayload(p){
    if(!boundsOk(p)||!Region.validBytes(p.rgba,p.width*p.height*4)||
        !Region.validRuns(p.width,p.height,p.maskRuns))return false
    var b=Region.finish(p.width,p.height,p.maskRuns).bounds
    if(b.x!==0||b.y!==0||b.w!==p.width||b.h!==p.height)return false
    var mask=new Uint8Array(p.width*p.height)
    for(var i=0;i<p.maskRuns.length;i++){
        var r=p.maskRuns[i]
        mask.fill(1,r.y*p.width+r.x,r.y*p.width+r.x+r.w)
    }
    for(var j=0;j<mask.length;j++){
        var k=j*4
        if((!mask[j]||p.rgba[k+3]===0)&&(p.rgba[k]||p.rgba[k+1]||p.rgba[k+2]||p.rgba[k+3]))return false
    }
    return true
}
function copyPixel(src,si,dst,di){
    if(src[si+3]){dst[di]=src[si];dst[di+1]=src[si+1];dst[di+2]=src[si+2];dst[di+3]=src[si+3]}
}
function crop(rgba,width,height,runs){
    if(!Region.dimensions(width,height))return refuse("SELECTION_BOARD_LIMIT")
    if(!Region.validBytes(rgba,width*height*4))return refuse("SELECTION_INVALID_RGBA")
    if(!Region.validRuns(width,height,runs))return refuse("SELECTION_INVALID_OR_EMPTY")
    var b=Region.finish(width,height,runs).bounds, bytes=new Uint8Array(b.w*b.h*4), local=[]
    for(var i=0;i<runs.length;i++){
        var r=runs[i],x=r.x-b.x,y=r.y-b.y
        local.push({x:x,y:y,w:r.w})
        for(var j=0;j<r.w;j++)copyPixel(rgba,(r.y*width+r.x+j)*4,bytes,(y*b.w+x+j)*4)
    }
    return {ok:true,payload:{version:1,width:b.w,height:b.h,x:b.x,y:b.y,rgba:Array.from(bytes),maskRuns:local}}
}
// Affine matrix maps board edge coordinates (x,y) to
// (a*x+c*y+tx,b*x+d*y+ty). Nearest-pixel sampling deliberately preserves
// exact source bytes and hard selection edges; no implicit interpolation.
// Admission clips to destination board. An empty clipped result refuses;
// owner must not erase original selection before successful admission.
function transform(p,m,boardWidth,boardHeight){
    if(!validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    if(!worldDimensions(boardWidth,boardHeight))return refuse("SELECTION_BOARD_LIMIT")
    if(!m||![m.a,m.b,m.c,m.d,m.tx,m.ty].every(Number.isFinite)||
        Math.max(Math.abs(m.a),Math.abs(m.b),Math.abs(m.c),Math.abs(m.d))>512||
        Math.max(Math.abs(m.tx),Math.abs(m.ty))>4000000)return refuse("SELECTION_INVALID_MATRIX")
    var det=m.a*m.d-m.b*m.c
    if(Math.abs(det)<1e-8)return refuse("SELECTION_SINGULAR_MATRIX")
    var corners=[[p.x,p.y],[p.x+p.width,p.y],[p.x,p.y+p.height],[p.x+p.width,p.y+p.height]]
    var xs=[],ys=[]
    for(var i=0;i<corners.length;i++){
        xs.push(m.a*corners[i][0]+m.c*corners[i][1]+m.tx)
        ys.push(m.b*corners[i][0]+m.d*corners[i][1]+m.ty)
    }
    var x0=Math.max(0,Math.floor(Math.min.apply(null,xs))),x1=Math.min(boardWidth,Math.ceil(Math.max.apply(null,xs)))
    var y0=Math.max(0,Math.floor(Math.min.apply(null,ys))),y1=Math.min(boardHeight,Math.ceil(Math.max.apply(null,ys)))
    if(x1<=x0||y1<=y0)return refuse("SELECTION_EMPTY_TRANSFORM")
    var outW=x1-x0,outH=y1-y0
    if(!Region.dimensions(outW,outH))return refuse("SELECTION_TRANSFORM_PATCH_LIMIT")
    var mask=new Uint8Array(p.width*p.height),rgba=new Uint8Array(outW*outH*4),runs=[]
    for(var j=0;j<p.maskRuns.length;j++){
        var r=p.maskRuns[j];mask.fill(1,r.y*p.width+r.x,r.y*p.width+r.x+r.w)
    }
    for(var y=y0;y<y1;y++){
        var start=-1
        for(var x=x0;x<=x1;x++){
            var inside=false
            if(x<x1){
                var dx=x+.5-m.tx,dy=y+.5-m.ty
                var sx=Math.floor((m.d*dx-m.c*dy)/det-p.x),sy=Math.floor((-m.b*dx+m.a*dy)/det-p.y)
                if(sx>=0&&sx<p.width&&sy>=0&&sy<p.height&&mask[sy*p.width+sx]){
                    inside=true
                    copyPixel(p.rgba,(sy*p.width+sx)*4,rgba,((y-y0)*outW+x-x0)*4)
                }
            }
            if(inside&&start<0)start=x
            if(!inside&&start>=0){
                if(runs.length>=Region.MAX_RUNS)return refuse("SELECTION_COMPLEXITY_LIMIT")
                runs.push({x:start-x0,y:y-y0,w:x-start});start=-1
            }
        }
    }
    if(!runs.length)return refuse("SELECTION_EMPTY_TRANSFORM")
    var result=crop(rgba,outW,outH,runs)
    if(result.ok){result.payload.x+=x0;result.payload.y+=y0;if(!validPayload(result.payload))return refuse("SELECTION_INVALID_PAYLOAD")}
    return result
}
function boardRuns(p){
    if(!validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    return {ok:true,runs:p.maskRuns.map(function(r){return {x:r.x+p.x,y:r.y+p.y,w:r.w}})}
}

// Durable patches contain only visible color runs, not a second selection
// mask. Coordinates are local to the exact declared patch rectangle.
// Empty arrays intentionally represent all-transparent artwork.
function validRasterRuns(width,height,runs){
    if(!Region.dimensions(width,height)||!Array.isArray(runs)||runs.length>Region.MAX_RUNS)return false
    var prev=null,pixels=0
    for(var i=0;i<runs.length;i++){
        var r=runs[i]
        if(!r||Object.keys(r).length!==7||!Number.isInteger(r.x)||!Number.isInteger(r.y)||
            !Number.isInteger(r.w)||r.x<0||r.y<0||r.y>=height||r.w<1||r.x+r.w>width||
            ![r.r,r.g,r.b,r.a].every(function(v){return Number.isInteger(v)&&v>=0&&v<=255})||r.a===0)return false
        if(prev&&(r.y<prev.y||(r.y===prev.y&&(r.x<prev.x+prev.w||
            (r.x===prev.x+prev.w&&r.r===prev.r&&r.g===prev.g&&r.b===prev.b&&r.a===prev.a)))))return false
        pixels+=r.w;if(pixels>Region.MAX_PIXELS)return false
        prev=r
    }
    return true
}
function encodeRasterRuns(p){
    if(!validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    var runs=[]
    for(var y=0;y<p.height;y++){
        var x=0
        while(x<p.width){
            var i=(y*p.width+x)*4
            if(!p.rgba[i+3]){x++;continue}
            var color=[p.rgba[i],p.rgba[i+1],p.rgba[i+2],p.rgba[i+3]],start=x++
            while(x<p.width){
                var j=(y*p.width+x)*4
                if(p.rgba[j]!==color[0]||p.rgba[j+1]!==color[1]||p.rgba[j+2]!==color[2]||p.rgba[j+3]!==color[3])break
                x++
            }
            if(runs.length>=Region.MAX_RUNS)return refuse("SELECTION_RASTER_RUN_LIMIT")
            runs.push({x:start,y:y,w:x-start,r:color[0],g:color[1],b:color[2],a:color[3]})
        }
    }
    return {ok:true,width:p.width,height:p.height,x:p.x,y:p.y,runs:runs}
}
function decodeRasterRuns(width,height,runs){
    if(!validRasterRuns(width,height,runs))return refuse("SELECTION_INVALID_RASTER_RUNS")
    var rgba=new Uint8Array(width*height*4)
    for(var i=0;i<runs.length;i++){
        var r=runs[i]
        for(var x=r.x;x<r.x+r.w;x++){
            var j=(r.y*width+x)*4;rgba[j]=r.r;rgba[j+1]=r.g;rgba[j+2]=r.b;rgba[j+3]=r.a
        }
    }
    return {ok:true,rgba:Array.from(rgba)}
}
