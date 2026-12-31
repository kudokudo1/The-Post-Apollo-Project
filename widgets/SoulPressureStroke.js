.pragma library
// Pressure stroke samples are independent width and flow factors in permille.
// Freeze the response at pen-down, then retain resolved values alongside the
// logical points. The renderer never reads mutable device settings.
var MAX_DABS=4096, MAX_WORK=16000000;
function supported(tool){return ["pen","pencil","brush","eraser"].includes(tool);}
function clamp(v){return Math.max(0,Math.min(1,v));}
function validSample(s){return Array.isArray(s)&&s.length===2&&s.every(v=>Number.isInteger(v)&&v>=0&&v<=1000);}
function response(p,settings){
    if(!Number.isFinite(p)||!settings)return null;
    const r=clamp(Math.pow(clamp(p),settings.curve/100)*settings.sensitivity/100);
    return [settings.width,settings.opacity].map(v=>Math.round((1-v/100*(1-r))*1000));
}
function sampleWidth(width,factor){return Math.max(.5,width*factor/1000);}
function mix(a,b,t){return [Math.round(a[0]+(b[0]-a[0])*t),Math.round(a[1]+(b[1]-a[1])*t)];}
function plan(points,width,samples){
    if(!Array.isArray(points)||!points.length||!Array.isArray(samples)||samples.length!==points.length||!samples.every(validSample)||!Number.isFinite(width)||width<1||width>1000)return null;
    const out=[];let work=0;
    function emit(p,s,dir){const w=sampleWidth(width,s[0]);work+=(w+4)*(w+4);if(out.length>=MAX_DABS||work>MAX_WORK)return false;out.push([p[0],p[1],w,s[1]/1000,dir[0],dir[1]]);return true;}
    const first=points[0],second=points[1]??first;let dx=second[0]-first[0],dy=second[1]-first[1],len=Math.hypot(dx,dy);
    if(!emit(first,samples[0],len?[dx/len,dy/len]:[1,0]))return null;
    for(let i=1;i<points.length;i++){
        const a=points[i-1],b=points[i],s=samples[i-1],t=samples[i];
        dx=b[0]-a[0];dy=b[1]-a[1];len=Math.hypot(dx,dy);
        const span=Math.max(.25,Math.min(sampleWidth(width,s[0]),sampleWidth(width,t[0]))*.20),n=Math.max(1,Math.ceil(len/span));
        if(!Number.isFinite(n)||out.length+n>MAX_DABS)return null;
        const dir=len?[dx/len,dy/len]:[1,0];
        for(let j=1;j<=n;j++){const k=j/n;if(!emit([a[0]+dx*k,a[1]+dy*k],mix(s,t,k),dir))return null;}
    }
    return out;
}
function admit(points,width,samples){return plan(points,width,samples)!==null;}
function radial(distance,radius,core,step,hard){
    const edge=hard?(distance<=radius+1e-8?1:0):clamp((radius+step*.5-distance)/step);
    if(!edge||core>=1)return edge;
    const t=clamp((distance-radius*core)/Math.max(1e-8,radius*(1-core)));
    return edge*(1-t*t*(3-2*t));
}
// Bounded screen-space tiles. Hard paths request logical-pixel samples from
// caller. Max coverage prevents overlapping interpolation points from building
// opacity; a Brush with reduced density intentionally accumulates up to the
// local requested flow, not past it.
function render(mark,scale,panX,panY,width,height,emit,hard=false){
    const dabs=plan(mark.points,mark.width,mark.pressure);if(!dabs||!Number.isFinite(scale)||scale<=0||width<=0||height<=0)return false;
    const brush=mark.tool==="brush",square=mark.tool==="pen",density=brush?(mark.brush?.density??100)/100:1;
    const core=brush?(mark.softEdge===false?1:[0,.21,.42,.71,1][mark.brush?.hardness??2]):mark.softEdge===true?.6:1;
    const visible=[],size=Math.SQRT2;let work=0;
    for(const d of dabs){const x=d[0]*scale-panX,y=d[1]*scale-panY,r=d[2]*scale/2,reach=r*(square?size:1)+1;if(!d[3]||x+reach<0||y+reach<0||x-reach>width||y-reach>height)continue;visible.push([x,y,r,d[3],d[4],d[5],reach]);work+=(reach*2+2)**2;}
    const step=hard?1:Math.max(1,Math.ceil(Math.sqrt(work/MAX_WORK))),tile=64,tiles=new Map();
    for(const d of visible){const reach=d[6]+step*.5;const x0=Math.max(0,Math.floor((d[0]-reach)/step/tile)),y0=Math.max(0,Math.floor((d[1]-reach)/step/tile)),x1=Math.min(Math.ceil(width/step/tile),Math.ceil((d[0]+reach)/step/tile)),y1=Math.min(Math.ceil(height/step/tile),Math.ceil((d[1]+reach)/step/tile));for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){const key=x+","+y;if(!tiles.has(key))tiles.set(key,{x:x*tile,y:y*tile,dabs:[]});tiles.get(key).dabs.push(d);}}
    for(const t of tiles.values()){
        const tw=Math.min(tile,Math.ceil(width/step)-t.x),th=Math.min(tile,Math.ceil(height/step)-t.y);if(tw<=0||th<=0)continue;
        const mask=new Float32Array(tw*th),caps=density<1?new Float32Array(tw*th):null;
        for(const d of t.dabs){const reach=d[6]+step*.5,x0=Math.max(0,Math.floor((d[0]-reach)/step)-t.x),x1=Math.min(tw,Math.ceil((d[0]+reach)/step)-t.x),y0=Math.max(0,Math.floor((d[1]-reach)/step)-t.y),y1=Math.min(th,Math.ceil((d[1]+reach)/step)-t.y);
            for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){const dx=(t.x+x+.5)*step-d[0],dy=(t.y+y+.5)*step-d[1],distance=square?Math.max(Math.abs(dx*d[4]+dy*d[5]),Math.abs(-dx*d[5]+dy*d[4])):Math.hypot(dx,dy),a=radial(distance,d[2],core,step,hard)*d[3],i=y*tw+x;if(a<=0)continue;if(caps){caps[i]=Math.max(caps[i],a);mask[i]=Math.min(caps[i],mask[i]+(1-mask[i])*a*density);}else mask[i]=Math.max(mask[i],a);}
        }
        for(let y=0;y<th;y++){let prev=0,start=0;for(let x=0;x<=tw;x++){const a=x<tw?Math.round(mask[y*tw+x]*255):0;if(a===prev)continue;if(prev){const px=(t.x+start)*step,py=(t.y+y)*step;emit(px,py,Math.min((x-start)*step,width-px),Math.min(step,height-py),prev);}start=x;prev=a;}}
    }
    return true;
}
