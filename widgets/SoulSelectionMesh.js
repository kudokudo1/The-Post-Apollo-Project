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
function validateMesh(points){
    if(!Array.isArray(points)||points.length!==9||!points.every(function(p){
        return Array.isArray(p)&&p.length===2&&p.every(function(v){return Number.isFinite(v)&&Math.abs(v)<=4000000})
    }))return refuse("MESH_INVALID_POINTS")
    for(var i=0;i<9;i++)for(var j=i+1;j<9;j++)
        if(Math.hypot(points[i][0]-points[j][0],points[i][1]-points[j][1])<EPS)return refuse("MESH_DUPLICATE_POINTS")
    // An invertible orientation-preserving mesh may not reverse or collapse
    // any triangle. Explicit edge checks also reject nonlocal overlap, vertex
    // contacts and coincident edges in an otherwise locally positive map.
    var edges=[]
    for(var t=0;t<TRIANGLES.length;t++){
        var q=TRIANGLES[t]
        if(cross(points[q[0]],points[q[1]],points[q[2]])<=EPS)return refuse("MESH_FOLDED_OR_DEGENERATE")
        for(var k=0;k<3;k++){
            var a=Math.min(q[k],q[(k+1)%3]),b=Math.max(q[k],q[(k+1)%3])
            if(!edges.some(function(e){return e[0]===a&&e[1]===b}))edges.push([a,b])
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
function transform(p,points,boardWidth,boardHeight){
    if(!Selection.validPayload(p))return refuse("SELECTION_INVALID_PAYLOAD")
    if(!Selection.worldDimensions(boardWidth,boardHeight))return refuse("SELECTION_BOARD_LIMIT")
    var checked=validateMesh(points);if(!checked.ok)return checked
    var xs=points.map(function(v){return v[0]}),ys=points.map(function(v){return v[1]})
    var x0=Math.max(0,Math.floor(Math.min.apply(null,xs))),x1=Math.min(boardWidth,Math.ceil(Math.max.apply(null,xs)))
    var y0=Math.max(0,Math.floor(Math.min.apply(null,ys))),y1=Math.min(boardHeight,Math.ceil(Math.max.apply(null,ys)))
    if(x1<=x0||y1<=y0)return refuse("SELECTION_EMPTY_TRANSFORM")
    var w=x1-x0,h=y1-y0
    if(!Region.dimensions(w,h))return refuse("SELECTION_TRANSFORM_PATCH_LIMIT")
    // Each source triangle has its own fixed inverse. All shared edges map
    // identically; choose the first triangle for ties, never paint twice.
    var maps=TRIANGLES.map(function(q){
        var a=points[q[0]],b=points[q[1]],c=points[q[2]],sa=localSource(p,q[0]),sb=localSource(p,q[1]),sc=localSource(p,q[2])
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
    for(var y=0;y<h;y++){
        var start=-1,py=y0+y+.5
        for(var x=0;x<=w;x++){
            var inside=false,px=x0+x+.5
            if(x<w)for(var j=0;j<maps.length;j++){
                var m=maps[j]
                if(px<m.minX-EPS||px>m.maxX+EPS||py<m.minY-EPS||py>m.maxY+EPS)continue
                var vx=px-m.x,vy=py-m.y,u=(vx*m.ey-vy*m.ex)/m.det,v=(m.dx*vy-m.dy*vx)/m.det
                if(u< -EPS||v< -EPS||u+v>1+EPS)continue
                var sx=nearFloor(m.sx+u*m.sdx+v*m.sex),sy=nearFloor(m.sy+u*m.sdy+v*m.sey)
                if(sx>=0&&sx<p.width&&sy>=0&&sy<p.height&&mask[sy*p.width+sx]){
                    inside=true;Selection.copyPixel(p.rgba,(sy*p.width+sx)*4,rgba,(y*w+x)*4)
                }
                break
            }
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
