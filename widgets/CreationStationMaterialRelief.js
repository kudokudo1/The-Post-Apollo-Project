.pragma library

// Bounded geometric 3D specimen: actual sampled XYZ vertices, orthographic
// camera projection, surface normals, directional diffuse light and an
// analytic local highlight term. Painter ordering is approximate, not a
// depth-buffer renderer, physical transmission/refraction, or a solver.
var limits=Object.freeze({height:[0,100],tilt:[0,70],lightAngle:[0,359],lightElevation:[10,85],gloss:[0,100]});
var defaults=Object.freeze({height:36,tilt:38,lightAngle:315,lightElevation:48,gloss:22});
function validParameter(key,value) {
    return Object.prototype.hasOwnProperty.call(limits,key)&&Number.isInteger(value)
        &&value>=limits[key][0]&&value<=limits[key][1];
}
function normalize(settings) {
    if(!settings||typeof settings!=="object"||Object.keys(settings).length!==Object.keys(limits).length
            ||!Object.keys(limits).every(key=>validParameter(key,settings[key])))return null;
    return Object.assign({},settings);
}
function clamp(n,l,h) { return Math.max(l,Math.min(h,n)); }
function hash(n,seed) { const v=Math.sin(n*12.9898+seed*79.332+78.233)*43758.5453;return v-Math.floor(v); }
function mix(a,b,t) {return a+(b-a)*t;}
function smooth(t) {return t*t*(3-2*t);}
function noise(x,y,seed) {
    const i=Math.floor(x),j=Math.floor(y),u=smooth(x-i),v=smooth(y-j);
    return mix(mix(hash(i*131+j*59,seed),hash((i+1)*131+j*59,seed),u),
        mix(hash(i*131+(j+1)*59,seed),hash((i+1)*131+(j+1)*59,seed),u),v);
}
function vector(x,y,z){return {x:x,y:y,z:z};}
function sub(a,b){return vector(a.x-b.x,a.y-b.y,a.z-b.z);}
function dot(a,b){return a.x*b.x+a.y*b.y+a.z*b.z;}
function unit(v){const n=Math.hypot(v.x,v.y,v.z)||1;return vector(v.x/n,v.y/n,v.z/n);}
function cross(a,b){return vector(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
function normal(a,b,c){return unit(cross(sub(b,a),sub(c,a)));}
function direction(azimuth,elevation) {
    const a=azimuth*Math.PI/180,e=elevation*Math.PI/180;
    return vector(Math.cos(a)*Math.cos(e),Math.sin(a)*Math.cos(e),Math.sin(e));
}
function project(point,tilt) {
    const t=tilt*Math.PI/180;
    return {x:point.x,y:point.y*Math.cos(t)-point.z*Math.sin(t),
        depth:point.y*Math.sin(t)+point.z*Math.cos(t)};
}
function pigment(hue,saturation,value) {
    const h=((hue%360)+360)%360/60,k=Math.floor(h),f=h-k;
    const p=value*(1-saturation),q=value*(1-saturation*f),t=value*(1-saturation*(1-f));
    return [[value,t,p],[q,value,p],[p,value,t],[p,q,value],[t,p,value],[value,p,q]][k];
}
function baseColor(layer) {
    const tint=layer.tintStrength/1000,rich=pigment(layer.tintHue,.85,.72);
    return rich.map(v=>mix(.43,v,tint));
}
function shade(n,light,view,base,gloss) {
    const diffuse=Math.max(0,dot(n,light));
    // Analytic local Blinn-style highlight, not ray traced reflection.
    const halfVector=unit(vector(light.x+view.x,light.y+view.y,light.z+view.z));
    const spec=diffuse>0?Math.pow(Math.max(0,dot(n,halfVector)),mix(5,90,gloss))*gloss*.8:0;
    return base.map(c=>clamp(c*(.24+.77*diffuse)+spec,0,1));
}
function colorString(rgb) {return "#"+rgb.map(c=>Math.round(clamp(c,0,1)*255).toString(16).padStart(2,"0")).join("");}
function profile(layer,x,y) {
    const d=layer.density/1000,v=layer.mottle/1000,scale=layer.scale/100,
        angle=layer.angle*Math.PI/180,seed=layer.seed,curve=layer.bend/1000;
    const frequency=(4+d*11)/scale;
    const u=x*Math.cos(angle)+y*Math.sin(angle),w=-x*Math.sin(angle)+y*Math.cos(angle);
    const n=noise(x*frequency,y*frequency,seed);
    if(layer.pattern==="waves")return .5+.5*Math.sin(w*frequency*2.3+Math.sin(u*frequency*.7)*curve*2.7+n*v);
    if(layer.pattern==="scratches")return .12+.72*Math.pow(Math.abs(Math.sin(w*frequency*4+n*v)),12);
    if(layer.pattern==="cells") {
        // Nearest staggered lattice point creates a genuinely domed cell.
        const step=2/((2.5+d*4.5)/scale),sy=step*.8660254,row=Math.round(y/sy);
        let closest=Infinity;
        for(let r=row-1;r<=row+1;r++){
            const origin=r%2?step/2:0,col=Math.round((x-origin)/step);
            closest=Math.min(closest,Math.hypot(x-(col*step+origin),y-r*sy));
        }
        return (.5+.5*Math.cos(Math.PI*Math.min(1,closest/(step*.62))))*(.88+.12*n*v);
    }
    if(layer.pattern==="speckles")return Math.pow(n,3)*(.65+.35*v);
    if(layer.pattern==="fibers")return n*.025;
    return n*(.6+v*.4);
}
function validLayer(layer) {
    const ranges={density:[0,1000],strength:[0,1000],mottle:[0,1000],angle:[0,359],opacity:[0,1000],
        scale:[25,300],bend:[0,1000],seed:[0,9999],tintHue:[0,359],tintStrength:[0,1000]};
    return !!layer&&["grain","fibers","waves","cells","speckles","scratches"].includes(layer.pattern)
        &&Object.keys(ranges).every(key=>Number.isInteger(layer[key])&&layer[key]>=ranges[key][0]&&layer[key]<=ranges[key][1]);
}
function buildScene(layer,settings) {
    const s=normalize(settings);
    if(!s||!validLayer(layer))return null;
    const depth=s.height/100*.85,gloss=s.gloss/100,light=direction(s.lightAngle,s.lightElevation),
        view=direction(90,90-s.tilt),base=baseColor(layer),strength=layer.strength/1000;
    const width=2.8,length=1.8,nx=48,ny=32,points=[],elements=[];
    for(let j=0;j<=ny;j++) {
        const row=[];
        for(let i=0;i<=nx;i++) {
            const x=(i/nx-.5)*width,y=(j/ny-.5)*length;
            const z=depth*strength*(layer.density>0?profile(layer,x,y):0);
            row.push(vector(x,y,z));
        }
        points.push(row);
    }
    function triangle(a,b,c) {
        const n=normal(a,b,c),pts=[project(a,s.tilt),project(b,s.tilt),project(c,s.tilt)];
        elements.push({kind:"facet",points:pts,vertices:[a,b,c],normal:n,
            depth:(pts[0].depth+pts[1].depth+pts[2].depth)/3,
            color:colorString(shade(n,light,view,base,gloss))});
    }
    for(let j=0;j<ny;j++)for(let i=0;i<nx;i++){
        const a=points[j][i],b=points[j][i+1],c=points[j+1][i+1],d=points[j+1][i];
        triangle(a,b,c);triangle(a,c,d);
    }
    // Four visible thickness faces on the specimen, actual side geometry.
    function side(a,b) {
        const lowerA=vector(a.x,a.y,-.065),lowerB=vector(b.x,b.y,-.065);
        triangle(a,lowerA,lowerB);triangle(a,lowerB,b);
    }
    for(let i=0;i<nx;i++){side(points[0][i+1],points[0][i]);side(points[ny][i],points[ny][i+1]);}
    for(let j=0;j<ny;j++){side(points[j][0],points[j+1][0]);side(points[j+1][nx],points[j][nx]);}
    const strands=[];
    if(layer.pattern==="fibers"&&layer.density>0&&layer.strength>0) {
        const count=Math.min(700,Math.ceil(layer.density/1000*700)),angle=layer.angle*Math.PI/180;
        const seed=layer.seed,scale=layer.scale/100,variation=layer.mottle/1000,curve=layer.bend/1000;
        for(let i=0;i<count;i++){
            const k=i*13+19,x=(hash(k,seed)-.5)*width*.97,y=(hash(k+1,seed)-.5)*length*.97;
            const a=angle+(hash(k+3,seed)-.5)*variation*1.25,
                shaft=(.07+hash(k+5,seed)*.30)*scale*(.25+depth*1.25),
                h=depth*(.35+hash(k+6,seed)*.7)*strength;
            const start=depth*strength*profile(layer,x,y),vertices=[];
            for(let j=0;j<=4;j++) {
                const t=j/4,turn=curve*(t*t)*shaft*(hash(k+8,seed)-.5)*1.5,reach=t*t*.7+t*.3;
                vertices.push(vector(x+Math.cos(a)*shaft*reach-Math.sin(a)*turn,
                    y+Math.sin(a)*shaft*reach+Math.cos(a)*turn,start+h*Math.sin(t*Math.PI*.63)));
            }
            strands.push(vertices);
            for(let j=0;j<4;j++){
                const a=vertices[j],b=vertices[j+1],tangent=unit(sub(b,a)),
                    // Cylinder-normal approximation: perpendicular to strand
                    // axis and facing the light, not a painted highlight.
                    n=unit(sub(light,vector(tangent.x*dot(light,tangent),tangent.y*dot(light,tangent),tangent.z*dot(light,tangent)))),
                    p=project(a,s.tilt),q=project(b,s.tilt);
                elements.push({kind:"strand",points:[p,q],vertices:[a,b],normal:n,
                    depth:(p.depth+q.depth)/2,color:colorString(shade(n,light,view,base.map(v=>v*.68+.28*hash(k+9,seed)),gloss)),
                    width:(.008+strength*.008)*(1-j*.13)});
            }
        }
    }
    elements.sort((a,b)=>a.depth-b.depth);
    let minX=Infinity,minY=Infinity,maxX=-Infinity,maxY=-Infinity;
    for(const el of elements)for(const p of el.points){
        minX=Math.min(minX,p.x);minY=Math.min(minY,p.y);maxX=Math.max(maxX,p.x);maxY=Math.max(maxY,p.y);
    }
    return {elements:elements,points:points,strands:strands,bounds:{minX:minX,minY:minY,maxX:maxX,maxY:maxY}};
}
