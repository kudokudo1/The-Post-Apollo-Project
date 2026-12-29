// Shape-local normalized permille coordinates; edge slots may cross the perimeter.
.pragma library
var maxHoles = 8
function integer(v, min, max) {
    return Number.isInteger(v) && v >= min && v <= max
}
function valid(h) {
    return h && typeof h.id === "string" && h.id.length > 0
        && ["rectangle", "rounded", "radius", "chamfer", "ellipse"].indexOf(h.kind) >= 0
        && integer(h.centerX, 0, 1000) && integer(h.centerY, 0, 1000)
        && integer(h.width, 25, 1000) && integer(h.height, 25, 1000)
        && integer(h.radius, 0, 500)
        && (h.cut === undefined || integer(h.cut, 0, 500))
}
function normalize(holes) {
    if (!Array.isArray(holes) || holes.length > maxHoles) return null
    var ids = []
    var result = []
    for (var i=0; i<holes.length; ++i) {
        var h = holes[i]
        if (!valid(h) || ids.indexOf(h.id) >= 0) return null
        ids.push(h.id)
        // Legacy square records had a latent nonzero radius that was never
        // painted. Canonicalize to radius zero, preserving the actual cut.
        var kind = h.kind === "rectangle" || h.kind === "rounded" ? "radius" : h.kind
        result.push({id:h.id,kind:kind,centerX:h.centerX,centerY:h.centerY,
            width:h.width,height:h.height,radius:h.kind==="rectangle"?0:h.radius,
            cut:h.cut===undefined?100:h.cut})
    }
    return result
}
function newHole(id) {
    return {id:id,kind:"radius",centerX:500,centerY:500,width:250,height:250,radius:0,cut:100}
}
function bounds(h, width, height) {
    var w=h.width*width/1000, ht=h.height*height/1000
    return {x:h.centerX*width/1000-w/2,y:h.centerY*height/1000-ht/2,
        width:w,height:ht,radius:Math.min(w,ht)*h.radius/1000,cut:Math.min(w,ht)*(h.cut||0)/1000}
}
function path(ctx, h, width, height) {
    var b=bounds(h,width,height)
    var x=b.x,y=b.y,w=b.width,ht=b.height,r=b.radius
    ctx.beginPath()
    if (h.kind === "ellipse") ctx.ellipse(x,y,w,ht)
    else if (h.kind === "chamfer" && b.cut > 0) {
        var c=b.cut
        ctx.moveTo(x+c,y);ctx.lineTo(x+w-c,y);ctx.lineTo(x+w,y+c)
        ctx.lineTo(x+w,y+ht-c);ctx.lineTo(x+w-c,y+ht);ctx.lineTo(x+c,y+ht)
        ctx.lineTo(x,y+ht-c);ctx.lineTo(x,y+c);ctx.closePath()
    }
    else if ((h.kind === "radius" || h.kind === "rounded") && r > 0) {
        ctx.moveTo(x+r,y); ctx.lineTo(x+w-r,y)
        ctx.quadraticCurveTo(x+w,y,x+w,y+r); ctx.lineTo(x+w,y+ht-r)
        ctx.quadraticCurveTo(x+w,y+ht,x+w-r,y+ht); ctx.lineTo(x+r,y+ht)
        ctx.quadraticCurveTo(x,y+ht,x,y+ht-r); ctx.lineTo(x,y+r)
        ctx.quadraticCurveTo(x,y,x+r,y); ctx.closePath()
    } else ctx.rect(x,y,w,ht)
}
