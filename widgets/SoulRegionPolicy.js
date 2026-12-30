.pragma library

// Logical 1:1 raster coordinates. No viewport or guide pixels are implied.
// The caller owns the exact active-layer sample and durable mark admission.
var MAX_SIDE = 512
var MAX_PIXELS = MAX_SIDE * MAX_SIDE
var MAX_RUNS = 32768
var MAX_VERTICES = 256

function refuse(reason) { return {ok:false,reason:reason} }
function dimensions(width,height) {
    return Number.isInteger(width) && Number.isInteger(height) && width>=1 && height>=1 &&
        width<=MAX_SIDE && height<=MAX_SIDE
}
function validRuns(width,height,runs) {
    if (!dimensions(width,height) || !Array.isArray(runs) || !runs.length || runs.length>MAX_RUNS)
        return false
    var lastY=-1, lastEnd=-1, pixels=0
    for (var i=0;i<runs.length;i++) {
        var r=runs[i]
        if (!r || Object.keys(r).length!==3 || !Number.isInteger(r.x) || !Number.isInteger(r.y) ||
            !Number.isInteger(r.w) || r.x<0 || r.y<0 || r.y>=height || r.w<1 || r.x+r.w>width ||
            r.y<lastY || (r.y===lastY && r.x<=lastEnd))
            return false
        lastY=r.y; lastEnd=r.x+r.w; pixels+=r.w
        if (pixels>MAX_PIXELS) return false
    }
    return true
}
function finish(width,height,runs) {
    if (!runs.length) return refuse("EMPTY_REGION")
    if (!validRuns(width,height,runs)) return refuse("REGION_COMPLEXITY_LIMIT")
    var minX=width, minY=height, maxX=0, maxY=0, pixels=0
    for (var i=0;i<runs.length;i++) {
        var r=runs[i]
        minX=Math.min(minX,r.x); minY=Math.min(minY,r.y)
        maxX=Math.max(maxX,r.x+r.w); maxY=Math.max(maxY,r.y+1); pixels+=r.w
    }
    return {ok:true,runs:runs,pixels:pixels,bounds:{x:minX,y:minY,w:maxX-minX,h:maxY-minY}}
}
function validBytes(rgba,n) {
    if (!rgba || rgba.length!==n) return false
    for (var i=0;i<n;i++)
        if (!Number.isInteger(rgba[i]) || rgba[i]<0 || rgba[i]>255) return false
    return true
}
// Color distance uses maximum channel difference in premultiplied RGBA,
// with tolerance 0..255. Hidden RGB on alpha-zero pixels is immaterial.
// Adjacent pixels join only orthogonally, never across diagonal corners.
// Membership compares to the clicked seed color, never to a moving neighbor.
function flood(rgba,width,height,x,y,tolerance) {
    if (!dimensions(width,height)) return refuse("REGION_BOARD_LIMIT")
    if (!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x>=width||y>=height)
        return refuse("REGION_SEED_OUTSIDE")
    if (!Number.isInteger(tolerance)||tolerance<0||tolerance>255)
        return refuse("REGION_INVALID_TOLERANCE")
    var n=width*height
    if (!validBytes(rgba,n*4)) return refuse("REGION_INVALID_RGBA")
    var seed=(y*width+x)*4, sa=rgba[seed+3], sr=rgba[seed]*sa,
        sg=rgba[seed+1]*sa, sb=rgba[seed+2]*sa, limit=tolerance*255
    var seen=new Uint8Array(n), queue=new Int32Array(n), head=0, tail=0
    function tryPixel(p) {
        if (seen[p]) return
        var j=p*4,a=rgba[j+3]
        if (Math.abs(a-sa)>tolerance || Math.abs(rgba[j]*a-sr)>limit ||
            Math.abs(rgba[j+1]*a-sg)>limit || Math.abs(rgba[j+2]*a-sb)>limit) {
            seen[p]=1; return
        }
        seen[p]=2; queue[tail++]=p
    }
    tryPixel(y*width+x)
    while (head<tail) {
        var p=queue[head++], col=p%width
        if (col>0) tryPixel(p-1)
        if (col+1<width) tryPixel(p+1)
        if (p>=width) tryPixel(p-width)
        if (p+width<n) tryPixel(p+width)
    }
    var runs=[]
    for(var row=0;row<height;row++) {
        var c=0, offset=row*width
        while(c<width) {
            if (seen[offset+c]!==2) { c++; continue }
            var start=c
            while(c<width && seen[offset+c]===2) c++
            if(runs.length>=MAX_RUNS) return refuse("REGION_COMPLEXITY_LIMIT")
            runs.push({x:start,y:row,w:c-start})
        }
    }
    return finish(width,height,runs)
}
// Pixel-center even-odd polygon selection, including self-intersection.
// Scanline intersections, not a board-sized bitmap. Both algorithms use
// the same canonical row-run mask, ordered, bounded, with no overlap.
function lasso(width,height,points) {
    if (!dimensions(width,height)) return refuse("REGION_BOARD_LIMIT")
    if (!Array.isArray(points)||points.length<3||points.length>MAX_VERTICES)
        return refuse("REGION_INVALID_POLYGON")
    var minY=height,maxY=0
    for(var i=0;i<points.length;i++) {
        var p=points[i]
        if (!Array.isArray(p)||p.length!==2||!Number.isFinite(p[0])||!Number.isFinite(p[1])||
            p[0]<0||p[0]>width||p[1]<0||p[1]>height)
            return refuse("REGION_INVALID_POLYGON")
        minY=Math.min(minY,p[1]);maxY=Math.max(maxY,p[1])
    }
    var runs=[]
    var startY=Math.max(0,Math.ceil(minY-.5)),endY=Math.min(height,Math.ceil(maxY-.5))
    for(var y=startY;y<endY;y++) {
        var py=y+.5,xs=[]
        for(var j=0,k=points.length-1;j<points.length;k=j++) {
            var a=points[k],b=points[j]
            if ((a[1]<=py&&b[1]>py)||(b[1]<=py&&a[1]>py))
                xs.push(a[0]+(py-a[1])*(b[0]-a[0])/(b[1]-a[1]))
        }
        xs.sort(function(a,b){return a-b})
        for(var q=0;q+1<xs.length;q+=2) {
            var x0=Math.max(0,Math.ceil(xs[q]-.5)),x1=Math.min(width,Math.ceil(xs[q+1]-.5))
            if (x1<=x0) continue
            var prev=runs.length?runs[runs.length-1]:null
            if (prev && prev.y===y && prev.x+prev.w>=x0) {
                prev.w=Math.max(prev.x+prev.w,x1)-prev.x
            } else {
                if (runs.length>=MAX_RUNS) return refuse("REGION_COMPLEXITY_LIMIT")
                runs.push({x:x0,y:y,w:x1-x0})
            }
        }
    }
    return finish(width,height,runs)
}
function contains(runs,x,y) {
    if (!Array.isArray(runs)||!Number.isFinite(x)||!Number.isFinite(y)||x<0||y<0)
        return false
    var row=Math.floor(y), col=Math.floor(x), lo=0,hi=runs.length-1
    while(lo<=hi) {
        var mid=(lo+hi)>>1,r=runs[mid]
        if(r.y<row||(r.y===row&&r.x+r.w<=col)) lo=mid+1
        else if(r.y>row||(r.y===row&&r.x>col)) hi=mid-1
        else return true
    }
    return false
}

// Global samples compare against the same premultiplied seed but admit
// disconnected matches. Canonical output is identical to contiguous flood.
function globalMatch(rgba,width,height,x,y,tolerance) {
    if (!dimensions(width,height)) return refuse("REGION_BOARD_LIMIT")
    if (!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x>=width||y>=height)
        return refuse("REGION_SEED_OUTSIDE")
    if (!Number.isInteger(tolerance)||tolerance<0||tolerance>255)
        return refuse("REGION_INVALID_TOLERANCE")
    if (!validBytes(rgba,width*height*4)) return refuse("REGION_INVALID_RGBA")
    var seed=(y*width+x)*4,sa=rgba[seed+3],sr=rgba[seed]*sa,
        sg=rgba[seed+1]*sa,sb=rgba[seed+2]*sa,limit=tolerance*255,runs=[]
    function matches(p) {
        var j=p*4,a=rgba[j+3]
        return Math.abs(a-sa)<=tolerance && Math.abs(rgba[j]*a-sr)<=limit &&
            Math.abs(rgba[j+1]*a-sg)<=limit && Math.abs(rgba[j+2]*a-sb)<=limit
    }
    for(var row=0;row<height;row++) {
        var c=0,offset=row*width
        while(c<width) {
            if(!matches(offset+c)){c++;continue}
            var start=c
            while(c<width&&matches(offset+c))c++
            if(runs.length>=MAX_RUNS)return refuse("REGION_COMPLEXITY_LIMIT")
            runs.push({x:start,y:row,w:c-start})
        }
    }
    return finish(width,height,runs)
}
// All operations admit an empty selection deliberately. Empty result is
// success with no runs; callers must not interpret it as a whole board.
function combine(width,height,existing,incoming,operation) {
    if(!dimensions(width,height))return refuse("REGION_BOARD_LIMIT")
    if(!["replace","add","subtract","intersect"].includes(operation))return refuse("REGION_INVALID_OPERATION")
    if(!Array.isArray(existing)||!Array.isArray(incoming)||
        (existing.length&&!validRuns(width,height,existing))||
        (incoming.length&&!validRuns(width,height,incoming)))return refuse("REGION_INVALID_RUNS")
    var pixels=new Uint8Array(width*height)
    for(var i=0;i<existing.length;i++) {
        var r=existing[i],p=r.y*width+r.x
        for(var k=0;k<r.w;k++)pixels[p+k]|=1
    }
    for(var j=0;j<incoming.length;j++) {
        var s=incoming[j],q=s.y*width+s.x
        for(var l=0;l<s.w;l++)pixels[q+l]|=2
    }
    function selected(v) {
        return operation==="replace"?(v&2)!==0:operation==="add"?v!==0:
            operation==="subtract"?v===1:v===3
    }
    var runs=[]
    for(var y=0;y<height;y++) {
        var x=0,offset=y*width
        while(x<width) {
            if(!selected(pixels[offset+x])){x++;continue}
            var start=x
            while(x<width&&selected(pixels[offset+x]))x++
            if(runs.length>=MAX_RUNS)return refuse("REGION_COMPLEXITY_LIMIT")
            runs.push({x:start,y:y,w:x-start})
        }
    }
    return runs.length?finish(width,height,runs):{ok:true,runs:[],pixels:0,bounds:null}
}
