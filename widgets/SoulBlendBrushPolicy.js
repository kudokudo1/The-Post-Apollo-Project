.pragma library
.import "SoulRegionPolicy.js" as Region

// Deterministic local Blend / smudge brush. A soft circular carrier picks up
// the actual premultiplied artwork under the moving tip, then mixes carried
// pigment and alpha into the next footprint. No guide/paper, no hidden RGB,
// no global image blur or page-sized allocation.
var MAX_PATH_POINTS=4096
var MAX_RADIUS=128
var MAX_OPERATIONS=8000000
function refuse(reason){return {ok:false,reason:reason}}
function validPath(points,width,height){
    return Array.isArray(points)&&points.length>=1&&points.length<=MAX_PATH_POINTS&&points.every(function(p){
        return Array.isArray(p)&&p.length===2&&Number.isFinite(p[0])&&Number.isFinite(p[1])&&
            p[0]>=0&&p[0]<=width&&p[1]>=0&&p[1]<=height
    })
}
// Spacing measured along path, not per event/segment. Splitting a straight
// segment into multiple pointer samples leaves the same stamp sequence.
function pathStamps(points,radius){
    var step=Math.max(1,radius*.25),out=[points[0].slice()],distance=0,next=step
    for(var i=1;i<points.length;i++){
        var a=points[i-1],b=points[i],dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy)
        if(len<=1e-12)continue
        while(next<=distance+len+1e-10){
            var t=Math.max(0,Math.min(1,(next-distance)/len))
            if(out.length>=MAX_PATH_POINTS)return refuse("BLEND_OPERATION_LIMIT")
            out.push([a[0]+dx*t,a[1]+dy*t]);next+=step
        }
        distance+=len
    }
    var last=points[points.length-1],prior=out[out.length-1]
    if(Math.hypot(last[0]-prior[0],last[1]-prior[1])>1e-8){
        if(out.length>=MAX_PATH_POINTS)return refuse("BLEND_OPERATION_LIMIT")
        out.push(last.slice())
    }
    return {ok:true,stamps:out}
}
function footprint(point,radius,w,h){
    return [Math.max(0,Math.floor(point[0]-radius)),Math.max(0,Math.floor(point[1]-radius)),
        Math.min(w,Math.ceil(point[0]+radius)),Math.min(h,Math.ceil(point[1]+radius))]
}
function weight(x,y,point,radius){
    var t=1-Math.hypot(x+.5-point[0],y+.5-point[1])/radius
    return t<=0?0:t*t*(3-2*t)
}
function mix(a,b,t){return a+(b-a)*t}
function smudge(rgba,width,height,points,radius,opacity){
    if(!Region.dimensions(width,height))return refuse("BLEND_TILE_LIMIT")
    if(!Region.validBytes(rgba,width*height*4))return refuse("BLEND_INVALID_RGBA")
    if(!Number.isFinite(radius)||radius<.5||radius>MAX_RADIUS||!Number.isInteger(opacity)||opacity<0||opacity>100)
        return refuse("BLEND_INVALID_BRUSH")
    if(!validPath(points,width,height))return refuse("BLEND_INVALID_PATH")
    var stamped=pathStamps(points,radius)
    if(!stamped.ok)return stamped
    var stamps=stamped.stamps,boxes=[],ops=0
    // Reject excessive work before allocating mutable pixels. Two footprint
    // visits per moving stamp (pickup & deposition), one first pickup.
    for(var i=0;i<stamps.length;i++){
        var box=footprint(stamps[i],radius,width,height)
        ops+=(box[2]-box[0])*(box[3]-box[1])*(i===0?1:2)
        if(ops>MAX_OPERATIONS)return refuse("BLEND_OPERATION_LIMIT")
        boxes.push(box)
    }
    var output=Array.from(rgba)
    if(opacity===0||stamps.length<2)return {ok:true,rgba:output,changedRuns:[],bounds:null}
    var n=width*height,field=new Float32Array(n*4),touched=new Uint8Array(n)
    for(var i=0;i<n;i++){
        var p=i*4,a=rgba[p+3]/255
        field[p]=rgba[p]/255*a;field[p+1]=rgba[p+1]/255*a;field[p+2]=rgba[p+2]/255*a;field[p+3]=a
    }
    var strength=opacity/100,carry=null
    for(var s=0;s<stamps.length;s++){
        var pt=stamps[s],b=boxes[s],sum=[0,0,0,0],total=0
        for(var y=b[1];y<b[3];y++)for(var x=b[0];x<b[2];x++){
            var k=weight(x,y,pt,radius)
            if(k<=0)continue
            var j=(y*width+x)*4
            for(var c=0;c<4;c++)sum[c]+=field[j+c]*k
            total+=k
        }
        if(total<=0)continue
        for(var c=0;c<4;c++)sum[c]/=total
        if(carry===null){carry=sum;continue} // first contact picks up pigment
        // Retain carry through successive samples: stronger blend travels
        // further, but also picks up fresh pigment from the current footprint.
        var pickup=.12+.20*strength
        for(var c=0;c<4;c++)carry[c]=mix(carry[c],sum[c],pickup)
        for(var y=b[1];y<b[3];y++)for(var x=b[0];x<b[2];x++){
            var k=weight(x,y,pt,radius)*strength*.78
            if(k<=0)continue
            var px=y*width+x,j=px*4
            var changed=false
            for(var c=0;c<4;c++){
                var before=field[j+c],after=mix(before,carry[c],k)
                if(Math.abs(before-after)>1e-8){field[j+c]=after;changed=true}
            }
            if(changed)touched[px]=1
        }
    }
    var runs=[],minX=width,minY=height,maxX=0,maxY=0
    for(var y=0;y<height;y++){
        var start=-1
        for(var x=0;x<=width;x++){
            var changed=false
            if(x<width&&touched[y*width+x]){
                var j=(y*width+x)*4,a=Math.max(0,Math.min(1,field[j+3])),alpha=Math.round(a*255)
                // Preserve hidden RGB in an originally invisible pixel when
                // the final quantized pixel is still invisible (no mutation).
                var p=alpha===0?(rgba[j+3]===0?[rgba[j],rgba[j+1],rgba[j+2],0]:[0,0,0,0]):
                    [Math.round(Math.max(0,Math.min(1,field[j]/a))*255),
                     Math.round(Math.max(0,Math.min(1,field[j+1]/a))*255),
                     Math.round(Math.max(0,Math.min(1,field[j+2]/a))*255),alpha]
                for(var c=0;c<4;c++)if(p[c]!==rgba[j+c])changed=true
                if(changed)for(var c=0;c<4;c++)output[j+c]=p[c]
            }
            if(changed&&start<0)start=x
            if(!changed&&start>=0){
                if(runs.length>=Region.MAX_RUNS)return refuse("BLEND_COMPLEXITY_LIMIT")
                runs.push({x:start,y:y,w:x-start});minX=Math.min(minX,start);minY=Math.min(minY,y)
                maxX=Math.max(maxX,x);maxY=Math.max(maxY,y+1);start=-1
            }
        }
    }
    return {ok:true,rgba:output,changedRuns:runs,bounds:runs.length?{x:minX,y:minY,w:maxX-minX,h:maxY-minY}:null}
}
