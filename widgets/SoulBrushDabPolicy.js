.pragma library

// Five repeatable radial hardness detents. Middle maps the established .42
// core. Density is per-dab alpha; stroke opacity is applied once by caller.
var CORE=[0,.21,.42,.71,1];
var MAX_DABS=4096;
var MAX_WORK=16000000;
function valid(r){return !!r&&Number.isInteger(r.hardness)&&r.hardness>=0&&r.hardness<=4&&Number.isInteger(r.density)&&r.density>=0&&r.density<=100;}
function legacy(r){return valid(r)&&r.hardness===2&&r.density===100;}
function spacing(width){return Math.max(.5,width*.22);}
function count(points,width){
    if(!points?.length||!Number.isFinite(width)||!Number.isInteger(width*2)||width<1||width>1000)return Infinity;
    var total=0;for(var i=0;i<points.length;i++){var p=points[i];if(!p||!Number.isFinite(p[0])||!Number.isFinite(p[1]))return Infinity;if(i)total+=Math.hypot(p[0]-points[i-1][0],p[1]-points[i-1][1]);}
    return 1+Math.ceil(total/spacing(width));
}
function admit(points,width){var n=count(points,width);return n<=MAX_DABS&&n*(width+2)*(width+2)<=MAX_WORK;}
function plan(points,width){
    if(!admit(points,width))return null;
    var out=[[points[0][0],points[0][1]]],step=spacing(width),next=step,travel=0;
    for(var i=1;i<points.length;i++){var a=points[i-1],b=points[i],dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);if(len<=0)continue;
        while(next<=travel+len+1e-8){var t=Math.min(1,(next-travel)/len);out.push([a[0]+dx*t,a[1]+dy*t]);next+=step;}
        travel+=len;
    }
    var end=points[points.length-1],last=out[out.length-1];if(Math.hypot(end[0]-last[0],end[1]-last[1])>1e-7)out.push([end[0],end[1]]);
    return out.length<=MAX_DABS?out:null;
}
function clamp(v){return Math.max(0,Math.min(1,v));}
function coverage(distance,radius,hardness,step=1,hardEdge=false){
    if(radius<=0||distance>(hardEdge?radius+1e-8:radius+step*.5))return 0;
    var core=radius*CORE[hardness],edge=hardEdge?1:clamp((radius+step*.5-distance)/step);
    if(core>=radius)return edge;
    var t=clamp((distance-core)/(radius-core));return (1-t*t*(3-2*t))*edge;
}
// Compute exact independent alpha contributions, grouped into clipped row runs.
// No per-document bitmap. The full logical 1:1 render is exact within admitted
// workload. Extremely magnified previews adapt screen sample stride only.
function render(points,width,recipe,scale,panX,panY,viewWidth,viewHeight,emit,hardEdge=false){
    if(!valid(recipe)||recipe.density<=0||!Number.isFinite(scale)||scale<=0||viewWidth<=0||viewHeight<=0||typeof emit!=="function")return false;
    var p=plan(points,width);if(!p)return false;
    var radius=width*scale*.5,dabs=[],left=Infinity,top=Infinity,right=-Infinity,bottom=-Infinity;
    for(var q of p){var x=q[0]*scale-panX,y=q[1]*scale-panY;if(x+radius+1<0||x-radius-1>viewWidth||y+radius+1<0||y-radius-1>viewHeight)continue;dabs.push([x,y]);left=Math.min(left,x-radius-1);right=Math.max(right,x+radius+1);top=Math.min(top,y-radius-1);bottom=Math.max(bottom,y+radius+1);}
    if(!dabs.length)return true;
    var step=Math.max(1,Math.ceil(Math.sqrt(dabs.length*(radius*2+2)*(radius*2+2)/MAX_WORK)));
    var gx0=Math.max(0,Math.floor(left/step)),gy0=Math.max(0,Math.floor(top/step)),gx1=Math.min(Math.ceil(viewWidth/step),Math.ceil(right/step)),gy1=Math.min(Math.ceil(viewHeight/step),Math.ceil(bottom/step)),tile=128,den=recipe.density/100;
    for(var ty=gy0;ty<gy1;ty+=tile)for(var tx=gx0;tx<gx1;tx+=tile){
        var tw=Math.min(tile,gx1-tx),th=Math.min(tile,gy1-ty),mask=null;
        for(var dab of dabs){
            var reach=radius+step*.5,bx0=Math.max(tx,Math.floor((dab[0]-reach)/step)),by0=Math.max(ty,Math.floor((dab[1]-reach)/step)),bx1=Math.min(tx+tw,Math.ceil((dab[0]+reach)/step)),by1=Math.min(ty+th,Math.ceil((dab[1]+reach)/step));
            if(bx0>=bx1||by0>=by1)continue;
            if(!mask)mask=new Float32Array(tw*th);
            for(var y=by0;y<by1;y++)for(var x=bx0;x<bx1;x++){
                var idx=(y-ty)*tw+x-tx,old=mask[idx];if(old>=.999999)continue;
                var a=coverage(Math.hypot((x+.5)*step-dab[0],(y+.5)*step-dab[1]),radius,recipe.hardness,step,hardEdge)*den;
                if(a>0)mask[idx]=old+(1-old)*a;
            }
        }
        if(!mask)continue;
        for(var y=0;y<th;y++){var start=0,last=0;for(var x=0;x<=tw;x++){
            var a=x<tw?Math.round(mask[y*tw+x]*255):0;
            if(a===last)continue;
            if(last>0){var px=(tx+start)*step,py=(ty+y)*step;emit(px,py,Math.min((x-start)*step,viewWidth-px),Math.min(step,viewHeight-py),last);}
            start=x;last=a;
        }}
    }
    return true;
}
