.pragma library
.import "SoulSelectionTransform.js" as Selection
.import "SoulRegionPolicy.js" as Region

// Bounded 3×3 edge mesh, row-major in absolute board coordinates. The four
// cells each use the same TL→BR diagonal. Inverse barycentric sampling gives
// exact nearest-pixel RGBA and independent mask membership; no full page.
var TRIANGLES=[[0,1,4],[0,4,3],[1,2,5],[1,5,4],[3,4,7],[3,7,6],[4,5,8],[4,8,7]]
var EPS=1e-8
function refuse(reason){return {ok:false,reason:reason}}
function defaultPoints(p){
    if(!Selection.validPayload(p))return null
    var points=[]
    for(var y=0;y<3;y++)for(var x=0;x<3;x++)points.push([p.x+x*p.width/2,p.y+y*p.height/2])
    return points
}
// Exact selected-ink contour mesh. Scan alpha runs and merge identical
// vertical spans into rectangles. Split all shared edges at neighbouring
// rectangle vertices (no T-junctions); triangulate each occupied rectangle
// from an interior node. Empty islands/holes are not triangulated. All
// vertices are in board-edge coordinates, not screen/selection-box space.
var MAX_RECTS=96
var MAX_POINTS=256
var MAX_TRIANGLES=512
function planFor(p){
    if(!Selection.validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    var active={},rects=[],ink=0
    for(var y=0;y<p.height;y++){
        var next={}
        for(var x=0;x<p.width;){
            if(!p.rgba[(y*p.width+x)*4+3]){x++;continue}
            var start=x++
            while(x<p.width&&p.rgba[(y*p.width+x)*4+3])x++
            ink+=x-start
            var key=start+":"+x,r=active[key]
            next[key]=r?{x0:r.x0,x1:r.x1,y0:r.y0,y1:y+1}:{x0:start,x1:x,y0:y,y1:y+1}
            if(Object.keys(next).length>MAX_RECTS)return refuse("MESH_CONTOUR_COMPLEXITY_LIMIT // SELECT A SMALLER SHAPE")
        }
        for(var k of Object.keys(active))if(!next[k])rects.push(active[k])
        active=next
        if(rects.length+Object.keys(active).length>MAX_RECTS)return refuse("MESH_CONTOUR_COMPLEXITY_LIMIT // SELECT A SMALLER SHAPE")
    }
    rects=rects.concat(Object.keys(active).map(function(k){return active[k]}))
    if(!ink)return refuse("MESH_NO_VISIBLE_ARTWORK")
    if(ink===p.width*p.height)return {ok:true,kind:"rectangle",points:defaultPoints(p),triangles:TRIANGLES}
    var points=[],triangles=[],index={}
    function vertex(x,y){
        var key=x+":"+y
        if(index[key]!==undefined)return index[key]
        var i=points.length
        index[key]=i;points.push([p.x+x,p.y+y]);return i
    }
    // Corners on any rect boundary split that segment in every touching
    // tile, including corners at a T-shaped join or a hole edge.
    var corners=[]
    for(var r of rects)corners.push([r.x0,r.y0],[r.x1,r.y0],[r.x1,r.y1],[r.x0,r.y1])
    function edge(ax,ay,bx,by){
        var horizontal=ay===by,lo=horizontal?Math.min(ax,bx):Math.min(ay,by),hi=horizontal?Math.max(ax,bx):Math.max(ay,by)
        var fixed=horizontal?ay:ax,v=[lo,hi]
        for(var q of corners){var n=horizontal?q[0]:q[1],m=horizontal?q[1]:q[0];if(m===fixed&&n>lo&&n<hi&&!v.includes(n))v.push(n)}
        v.sort(function(a,b){return a-b});if((horizontal?bx<ax:by<ay))v.reverse()
        return v.slice(0,-1).map(function(n){return horizontal?vertex(n,fixed):vertex(fixed,n)})
    }
    for(var r of rects){
        var ring=edge(r.x0,r.y0,r.x1,r.y0).concat(edge(r.x1,r.y0,r.x1,r.y1),edge(r.x1,r.y1,r.x0,r.y1),edge(r.x0,r.y1,r.x0,r.y0))
        var center=vertex((r.x0+r.x1)/2,(r.y0+r.y1)/2)
        for(var i=0;i<ring.length;i++)triangles.push([ring[i],ring[(i+1)%ring.length],center])
        if(points.length>MAX_POINTS||triangles.length>MAX_TRIANGLES)return refuse("MESH_CONTOUR_COMPLEXITY_LIMIT // SELECT A SMALLER SHAPE")
    }
    return {ok:true,kind:"contour",points:points,triangles:triangles}
}
function meshEdges(triangles){
    var edges=[],seen={}
    for(var q of triangles)for(var k=0;k<3;k++){
        var a=Math.min(q[k],q[(k+1)%3]),b=Math.max(q[k],q[(k+1)%3]),key=a+":"+b
        if(!seen[key]){seen[key]=true;edges.push([a,b])}
    }
    return edges
}
function cross(a,b,c){return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])}
function sign(a){return a>EPS?1:a< -EPS?-1:0}
function onSegment(a,b,p){
    return sign(cross(a,b,p))===0&&p[0]>=Math.min(a[0],b[0])-EPS&&p[0]<=Math.max(a[0],b[0])+EPS&&
        p[1]>=Math.min(a[1],b[1])-EPS&&p[1]<=Math.max(a[1],b[1])+EPS
}
function intersect(a,b,c,d){
    var x=sign(cross(a,b,c)),y=sign(cross(a,b,d)),u=sign(cross(c,d,a)),v=sign(cross(c,d,b))
    return (x*y<0&&u*v<0)||(!x&&onSegment(a,b,c))||(!y&&onSegment(a,b,d))||
        (!u&&onSegment(c,d,a))||(!v&&onSegment(c,d,b))
}
function validateMesh(points,plan){
    var triangles=plan?plan.triangles:TRIANGLES,n=plan?plan.points.length:9
    if(!Array.isArray(triangles)||!triangles.length||triangles.length>MAX_TRIANGLES||n<3||n>MAX_POINTS||
       !triangles.every(function(t){return Array.isArray(t)&&t.length===3&&new Set(t).size===3&&t.every(function(i){return Number.isInteger(i)&&i>=0&&i<n})}))return refuse("MESH_INVALID_TOPOLOGY")
    if(!Array.isArray(points)||points.length!==n||!points.every(function(p){
        return Array.isArray(p)&&p.length===2&&p.every(function(v){return Number.isFinite(v)&&Math.abs(v)<=4000000})
    }))return refuse("MESH_INVALID_POINTS")
    for(var i=0;i<n;i++)for(var j=i+1;j<n;j++)
        if(Math.hypot(points[i][0]-points[j][0],points[i][1]-points[j][1])<EPS)return refuse("MESH_DUPLICATE_POINTS")
    // An invertible orientation-preserving mesh may not reverse or collapse
    // any triangle. Explicit edge checks also reject nonlocal overlap, vertex
    // contacts and coincident edges in an otherwise locally positive map.
    var edges=meshEdges(triangles)
    for(var q of triangles){
        if(cross(points[q[0]],points[q[1]],points[q[2]])<=EPS)return refuse("MESH_FOLDED_OR_DEGENERATE")
        // A disconnected island can otherwise move wholly inside a
        // different triangle without crossing an edge.
        if(plan&&plan.kind==="contour")for(var i=0;i<n;i++)if(!q.includes(i)){
            var p=points[i]
            if(cross(points[q[0]],points[q[1]],p)>EPS&&cross(points[q[1]],points[q[2]],p)>EPS&&cross(points[q[2]],points[q[0]],p)>EPS)
                return refuse("MESH_OVERLAPPING_TRIANGLES")
        }
    }
    for(var i=0;i<edges.length;i++)for(var j=i+1;j<edges.length;j++){
        var e=edges[i],f=edges[j],shared=e.find(function(v){return f.includes(v)})
        if(shared!==undefined){
            var a=points[shared],b=points[e[0]===shared?e[1]:e[0]],c=points[f[0]===shared?f[1]:f[0]]
            if(sign(cross(a,b,c))===0&&((b[0]-a[0])*(c[0]-a[0])+(b[1]-a[1])*(c[1]-a[1]))>EPS)
                return refuse("MESH_OVERLAPPING_EDGES")
        }else if(intersect(points[e[0]],points[e[1]],points[f[0]],points[f[1]]))
            return refuse("MESH_CROSSING_EDGES")
    }
    return {ok:true}
}
function localSource(p,i){return [(i%3)*p.width/2,Math.floor(i/3)*p.height/2]}
function nearFloor(n){var r=Math.round(n);return Math.floor(Math.abs(n-r)<1e-9?r:n)}
function transform(p,points,boardWidth,boardHeight,plan){
    if(!Selection.validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    if(!Selection.worldDimensions(boardWidth,boardHeight))return refuse("SELECTION_BOARD_LIMIT")
    var checked=validateMesh(points,plan);if(!checked.ok)return checked
    var xs=points.map(function(v){return v[0]}),ys=points.map(function(v){return v[1]})
    var x0=Math.max(0,Math.floor(Math.min.apply(null,xs))),x1=Math.min(boardWidth,Math.ceil(Math.max.apply(null,xs)))
    var y0=Math.max(0,Math.floor(Math.min.apply(null,ys))),y1=Math.min(boardHeight,Math.ceil(Math.max.apply(null,ys)))
    if(x1<=x0||y1<=y0)return refuse("SELECTION_EMPTY_TRANSFORM")
    var w=x1-x0,h=y1-y0
    if(!Region.dimensions(w,h))return refuse("SELECTION_TRANSFORM_PATCH_LIMIT")
    // Each source triangle has its own fixed inverse. All shared edges map
    // identically; choose the first triangle for ties, never paint twice.
    function source(i){return plan?[plan.points[i][0]-p.x,plan.points[i][1]-p.y]:localSource(p,i)}
    var maps=(plan?plan.triangles:TRIANGLES).map(function(q){
        var a=points[q[0]],b=points[q[1]],c=points[q[2]],sa=source(q[0]),sb=source(q[1]),sc=source(q[2])
        var dx=b[0]-a[0],dy=b[1]-a[1],ex=c[0]-a[0],ey=c[1]-a[1]
        return {x:a[0],y:a[1],dx:dx,dy:dy,ex:ex,ey:ey,det:dx*ey-dy*ex,
            sx:sa[0],sy:sa[1],sdx:sb[0]-sa[0],sdy:sb[1]-sa[1],sex:sc[0]-sa[0],sey:sc[1]-sa[1],
            minX:Math.min(a[0],b[0],c[0]),maxX:Math.max(a[0],b[0],c[0]),
            minY:Math.min(a[1],b[1],c[1]),maxY:Math.max(a[1],b[1],c[1])}
    })
    var mask=new Uint8Array(p.width*p.height),rgba=new Uint8Array(w*h*4),runs=[]
    for(var i=0;i<p.maskRuns.length;i++){
        var r=p.maskRuns[i];mask.fill(1,r.y*p.width+r.x,r.y*p.width+r.x+r.w)
    }
    // Rasterize each triangle's bounded destination extent, not every
    // output pixel against every triangle. Shared-edge ties sample once.
    var coverage=new Uint8Array(w*h),budget=0
    for(var m of maps){
        var left=Math.max(x0,Math.ceil(m.minX-.5-EPS)),right=Math.min(x1-1,Math.floor(m.maxX-.5+EPS))
        var top=Math.max(y0,Math.ceil(m.minY-.5-EPS)),bottom=Math.min(y1-1,Math.floor(m.maxY-.5+EPS))
        budget+=Math.max(0,right-left+1)*Math.max(0,bottom-top+1)
        if(budget>Region.MAX_PIXELS*16)return refuse("MESH_RASTER_COMPLEXITY_LIMIT")
        for(var py=top;py<=bottom;py++)for(var px=left;px<=right;px++){
            var index=(py-y0)*w+px-x0
            if(coverage[index])continue
            var vx=px+.5-m.x,vy=py+.5-m.y,u=(vx*m.ey-vy*m.ex)/m.det,v=(m.dx*vy-m.dy*vx)/m.det
            if(u< -EPS||v< -EPS||u+v>1+EPS)continue
            var sx=nearFloor(m.sx+u*m.sdx+v*m.sex),sy=nearFloor(m.sy+u*m.sdy+v*m.sey),i=sy*p.width+sx
            if(sx>=0&&sx<p.width&&sy>=0&&sy<p.height&&mask[i]&&(!plan||plan.kind!=="contour"||p.rgba[i*4+3])){
                coverage[index]=1;Selection.copyPixel(p.rgba,i*4,rgba,index*4)
            }
        }
    }
    for(var y=0;y<h;y++){
        var start=-1
        for(var x=0;x<=w;x++){
            var inside=x<w&&coverage[y*w+x]
            if(inside&&start<0)start=x
            if(!inside&&start>=0){
                if(runs.length>=Region.MAX_RUNS)return refuse("SELECTION_COMPLEXITY_LIMIT")
                runs.push({x:start,y:y,w:x-start});start=-1
            }
        }
    }
    if(!runs.length)return refuse("SELECTION_EMPTY_TRANSFORM")
    var result=Selection.crop(rgba,w,h,runs)
    if(result.ok){result.payload.x+=x0;result.payload.y+=y0;if(!Selection.validPayload(result.payload))return refuse("SELECTION_INVALID_PAYLOAD")}
    return result
}
