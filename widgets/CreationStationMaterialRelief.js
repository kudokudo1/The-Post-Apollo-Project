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

// Shape/Form inspection: clip the underlying XY surface before assigning Z
// and projecting. No screen-space cut of a rectangular relief image.
function contour(x,y,w,h,shape,polygonFn,quadraticRadius) {
    if(!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0)return [];
    let points=[];
    if(shape.ellipse===true) {
        for(let i=0;i<96;i++){
            const a=-Math.PI/2+i*Math.PI*2/96;
            points.push([w/2+w/2*Math.cos(a),h/2+h/2*Math.sin(a)]);
        }
    } else if(shape.polygonSides>0) {
        points=polygonFn(w,h,shape.polygonSides);
    } else {
        const cut=clamp(shape.chamferCut||0,0,Math.min(w,h)/2);
        const r=clamp(shape.cornerRadius||0,0,Math.min(w,h)/2);
        if(cut>0)points=[[cut,0],[w-cut,0],[w,cut],[w,h-cut],[w-cut,h],[cut,h],[0,h-cut],[0,cut]];
        else if(r>0) {
            const centers=[[w-r,r],[w-r,h-r],[r,h-r],[r,r]];
            for(let k=0;k<4;k++){
                if(quadraticRadius) {
                    // Match the existing NegativeRecipe quadratic corner.
                    const a=-Math.PI/2+k*Math.PI/2,b=a+Math.PI/2,c=centers[k];
                    const p=[c[0]+r*Math.cos(a),c[1]+r*Math.sin(a)],q=[c[0]+r*Math.cos(b),c[1]+r*Math.sin(b)];
                    const control=[p[0]+q[0]-c[0],p[1]+q[1]-c[1]];
                    for(let j=0;j<=12;j++){
                        const t=j/12,u=1-t;
                        points.push([u*u*p[0]+2*u*t*control[0]+t*t*q[0],u*u*p[1]+2*u*t*control[1]+t*t*q[1]]);
                    }
                } else {
                    for(let j=0;j<=12;j++){
                        const a=-Math.PI/2+k*Math.PI/2+j*Math.PI/24,c=centers[k];
                        points.push([c[0]+r*Math.cos(a),c[1]+r*Math.sin(a)]);
                    }
                }
            }
        } else points=[[0,0],[w,0],[w,h],[0,h]];
    }
    return clean(points.map(p=>[p[0]+x,p[1]+y]));
}
function clean(points) {
    const result=[];
    for(const p of points)if(!result.length||Math.hypot(p[0]-result[result.length-1][0],p[1]-result[result.length-1][1])>1e-9)result.push(p);
    if(result.length>1&&Math.hypot(result[0][0]-result[result.length-1][0],result[0][1]-result[result.length-1][1])<=1e-9)result.pop();
    return result;
}
function bounds2(poly) {
    return {minX:Math.min(...poly.map(p=>p[0])),minY:Math.min(...poly.map(p=>p[1])),
        maxX:Math.max(...poly.map(p=>p[0])),maxY:Math.max(...poly.map(p=>p[1]))};
}
function overlaps(a,b) {return a.minX<=b.maxX&&a.maxX>=b.minX&&a.minY<=b.maxY&&a.maxY>=b.minY;}
function signedEdge(a,b,p) {return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0]);}
function contains(poly,p) {return poly.every((a,i)=>signedEdge(a,poly[(i+1)%poly.length],p)>=-1e-8);}
function split(poly,a,b,keepInside) {
    if(poly.length<3)return [];
    const result=[];
    const ds=poly.map(p=>signedEdge(a,b,p));
    for(let i=0;i<poly.length;i++){
        const p=poly[i],q=poly[(i+1)%poly.length],d=ds[i],e=ds[(i+1)%poly.length];
        const inside=keepInside?d>=-1e-10:d<=1e-10,next=keepInside?e>=-1e-10:e<=1e-10;
        if(inside)result.push(p);
        if(inside!==next&&Math.abs(d-e)>1e-14){
            const t=clamp(d/(d-e),0,1);
            result.push([mix(p[0],q[0],t),mix(p[1],q[1],t)]);
        }
    }
    return clean(result);
}
function area(poly) {
    let sum=0;
    for(let i=0;i<poly.length;i++){
        const p=poly[i],q=poly[(i+1)%poly.length];sum+=p[0]*q[1]-p[1]*q[0];
    }
    return Math.abs(sum)/2;
}
function usable(poly) {return poly.length>=3&&area(poly)>1e-10;}
function intersect(poly,clip) {
    let current=poly;
    for(let i=0;i<clip.length&&current.length>=3;i++)current=split(current,clip[i],clip[(i+1)%clip.length],true);
    return usable(current)?current:[];
}
function subtract(poly,clip) {
    // A convex clip partitions one polygon into non-overlapping outside
    // fragments. Only the final intersection is discarded; no black cover.
    let current=poly,result=[];
    for(let i=0;i<clip.length&&usable(current);i++){
        const a=clip[i],b=clip[(i+1)%clip.length],outside=split(current,a,b,false);
        if(usable(outside))result.push(outside);
        current=split(current,a,b,true);
    }
    return result;
}
function prepareDomain(poly) {return {poly:poly,bounds:bounds2(poly)};}
function hexRgb(hex) {
    if(typeof hex!=="string"||!/^#[0-9a-f]{6}$/i.test(hex))return null;
    return [1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255);
}
function makeDomains(shapes,bounds,completeForm,polygonFn,holeBoundsFn) {
    if(!Array.isArray(shapes)||shapes.length<1||shapes.length>6||!bounds||
       !Number.isFinite(bounds.width)||!Number.isFinite(bounds.height)||bounds.width<=0||bounds.height<=0)return null;
    const worldScale=Math.min(2.8/bounds.width,1.8/bounds.height);
    const domains=[];
    for(const shape of shapes) {
        if(!shape||!Number.isFinite(shape.logicalWidth)||!Number.isFinite(shape.logicalHeight)||
                shape.logicalWidth<=0||shape.logicalHeight<=0)return null;
        const w=shape.logicalWidth*worldScale,h=shape.logicalHeight*worldScale,
            cx=(shape.centerX-bounds.centerX)*worldScale,cy=(shape.centerY-bounds.centerY)*worldScale,
            x=cx-w/2,y=cy-h/2;
        const geometry={ellipse:shape.ellipse===true,polygonSides:shape.polygonSides||0,
            cornerRadius:(shape.cornerRadius||0)*worldScale,chamferCut:(shape.chamferCut||0)*worldScale};
        const outer=contour(x,y,w,h,geometry,polygonFn,false);
        if(!usable(outer))return null;
        const domain={id:shape.id,centerX:cx,centerY:cy,x:x,y:y,width:w,height:h,worldScale:worldScale,
            outer:prepareDomain(outer),holes:[],positive:[]};
        if(completeForm) {
            for(const hole of shape.negativeHoles||[]) {
                const b=holeBoundsFn(hole,w,h);
                const g={ellipse:hole.kind==="ellipse",polygonSides:0,
                    cornerRadius:["radius","rounded"].includes(hole.kind)?b.radius:0,
                    chamferCut:hole.kind==="chamfer"?b.cut:0};
                const poly=contour(x+b.x,y+b.y,b.width,b.height,g,polygonFn,true);
                if(usable(poly))domain.holes.push(prepareDomain(poly));
            }
            for(const positive of shape.positiveLayers||[]) {
                const color=hexRgb(positive.color);
                if(!color||positive.opacity===0)continue;
                const ix=w*positive.insetX/1000,iy=h*positive.insetY/1000,inset=Math.min(ix,iy);
                const g={ellipse:geometry.ellipse,polygonSides:geometry.polygonSides,
                    cornerRadius:Math.max(0,geometry.cornerRadius-inset),
                    chamferCut:Math.max(0,geometry.chamferCut-(2-Math.SQRT2)*inset)};
                const poly=contour(x+ix,y+iy,w-2*ix,h-2*iy,g,polygonFn,false);
                if(usable(poly))domain.positive.push(Object.assign(prepareDomain(poly),{color:color,opacity:positive.opacity/1000}));
            }
        }
        domains.push(domain);
    }
    return domains;
}
function domainContains(domain,p) {
    return contains(domain.outer.poly,p)&&!domain.holes.some(h=>contains(h.poly,p));
}
function segmentInterval(a,b,poly) {
    let lo=0,hi=1;
    for(let i=0;i<poly.length;i++){
        const p=poly[i],q=poly[(i+1)%poly.length],d=signedEdge(p,q,a),e=signedEdge(p,q,b);
        if(d<-1e-9&&e<-1e-9)return null;
        if(d<-1e-9||e<-1e-9){
            const t=d/(d-e);
            if(d<-1e-9)lo=Math.max(lo,t);else hi=Math.min(hi,t);
            if(lo>=hi)return null;
        }
    }
    return [lo,hi];
}
function segmentFragments(a,b,domain) {
    const outer=segmentInterval(a,b,domain.outer.poly);
    if(!outer)return [];
    let intervals=[outer];
    for(const hole of domain.holes){
        const hit=segmentInterval(a,b,hole.poly);
        if(!hit)continue;
        const next=[];
        for(const v of intervals){
            if(v[1]<=hit[0]||v[0]>=hit[1])next.push(v);
            else {
                if(v[0]<hit[0])next.push([v[0],hit[0]]);
                if(v[1]>hit[1])next.push([hit[1],v[1]]);
            }
        }
        intervals=next;
    }
    return intervals;
}
function clipTriangle(tri,domain,base) {
    const outline=domain.outer.poly;
    if(!overlaps(bounds2(tri),domain.outer.bounds))return [];
    const outer=tri.every(p=>contains(outline,p))?tri:intersect(tri,outline);
    if(!usable(outer))return [];
    let fragments=[outer];
    for(const hole of domain.holes){
        const next=[];
        for(const f of fragments) {
            if(!overlaps(bounds2(f),hole.bounds)||!usable(intersect(f,hole.poly)))next.push(f);
            else if(!f.every(p=>contains(hole.poly,p)))next.push(...subtract(f,hole.poly));
        }
        if(next.length>256)return null;
        fragments=next;
    }
    let colored=fragments.map(poly=>({poly:poly,color:base}));
    // Positive fills follow their authored footprint and ordinary opacity
    // over the same 3D surface; no invented thickness or relief hierarchy.
    for(const layer of domain.positive){
        const next=[];
        for(const f of colored){
            if(!overlaps(bounds2(f.poly),layer.bounds)){next.push(f);continue;}
            const color=f.color.map((c,i)=>mix(c,layer.color[i],layer.opacity));
            if(f.poly.every(p=>contains(layer.poly,p)))next.push({poly:f.poly,color:color});
            else {
                const inside=intersect(f.poly,layer.poly);
                if(!usable(inside)){next.push(f);continue;}
                next.push({poly:inside,color:color});
                for(const outside of subtract(f.poly,layer.poly))next.push({poly:outside,color:f.color});
            }
        }
        if(next.length>256)return null;
        colored=next;
    }
    return colored;
}
function buildAssembly(layer,settings,domains) {
    const s=normalize(settings);
    if(!s||!validLayer(layer)||!Array.isArray(domains)||!domains.length)return null;
    const elements=[],strands=[],base=baseColor(layer),light=direction(s.lightAngle,s.lightElevation),
        view=direction(90,90-s.tilt),gloss=s.gloss/100,strength=layer.strength/1000;
    // Budget the grid across all registered shapes; the default swatch
    // renderer remains exact. Independent shape proportions stay physical.
    const grid=Math.max(14,Math.round(40/Math.sqrt(domains.length)));
    for(const domain of domains) {
        const width=domain.width,height=domain.height,depth=s.height/100*Math.min(.85,96*domain.worldScale),
            unitScale=Math.max(.05,domain.worldScale/(2.8/320));
        const nx=Math.max(6,Math.round(grid*width/Math.max(width,height))),
            ny=Math.max(6,Math.round(grid*height/Math.max(width,height)));
        function heightAt(x,y) {
            return depth*strength*(layer.density>0?profile(layer,(x-domain.centerX)/unitScale,(y-domain.centerY)/unitScale):0);
        }
        function face(a,b,c,color,kind) {
            const n=normal(a,b,c),pts=[project(a,s.tilt),project(b,s.tilt),project(c,s.tilt)];
            elements.push({kind:kind||"facet",shapeId:domain.id,points:pts,vertices:[a,b,c],normal:n,
                depth:(pts[0].depth+pts[1].depth+pts[2].depth)/3,
                color:colorString(shade(n,light,view,color,gloss)),pigment:colorString(color)});
        }
        function surfacePoint(p) {return vector(p[0],p[1],heightAt(p[0],p[1]));}
        for(let j=0;j<ny;j++)for(let i=0;i<nx;i++){
            const x=domain.x+width*i/nx,y=domain.y+height*j/ny,xx=x+width/nx,yy=y+height/ny;
            for(const tri of [[[x,y],[xx,y],[xx,yy]],[[x,y],[xx,yy],[x,yy]]]){
                const clipped=clipTriangle(tri,domain,base);
                if(!clipped)return null;
                for(const f of clipped) {
                    const a=surfacePoint(f.poly[0]);
                    for(let k=1;k+1<f.poly.length;k++)face(a,surfacePoint(f.poly[k]),surfacePoint(f.poly[k+1]),f.color,"facet");
                }
                if(elements.length>18000)return null;
            }
        }
        // Shallow outer thickness is actual geometry; an aperture crossing
        // an outer edge removes the corresponding side segment as well.
        const outer=domain.outer.poly;
        for(let i=0;i<outer.length;i++){
            const p=outer[i],q=outer[(i+1)%outer.length];
            // Split against holes while retaining this exact boundary.
            const intervals=segmentFragments(p,q,domain);
            for(const t of intervals){
                const a=surfacePoint([mix(p[0],q[0],t[0]),mix(p[1],q[1],t[0])]),
                    b=surfacePoint([mix(p[0],q[0],t[1]),mix(p[1],q[1],t[1])]);
                const c=vector(a.x,a.y,-.065*unitScale),d=vector(b.x,b.y,-.065*unitScale);
                face(a,d,c,base,"side");face(a,b,d,base,"side");
            }
        }
        if(layer.pattern==="fibers"&&layer.density>0&&layer.strength>0){
            const count=Math.min(700,Math.ceil(layer.density/1000*700/domains.length)),
                angle=layer.angle*Math.PI/180,seed=layer.seed,variation=layer.mottle/1000,
                scale=layer.scale/100,curve=layer.bend/1000;
            for(let i=0;i<count;i++){
                const k=i*13+19,x=domain.x+hash(k,seed)*width,y=domain.y+hash(k+1,seed)*height;
                if(!domainContains(domain,[x,y]))continue;
                const a=angle+(hash(k+3,seed)-.5)*variation*1.25,
                    shaft=(.07+hash(k+5,seed)*.30)*scale*(.25+depth*1.25)*unitScale,
                    h=depth*(.35+hash(k+6,seed)*.7)*strength,start=heightAt(x,y),vertices=[];
                for(let j=0;j<=4;j++){
                    const t=j/4,turn=curve*t*t*shaft*(hash(k+8,seed)-.5)*1.5,reach=t*t*.7+t*.3;
                    vertices.push(vector(x+Math.cos(a)*shaft*reach-Math.sin(a)*turn,
                        y+Math.sin(a)*shaft*reach+Math.cos(a)*turn,start+h*Math.sin(t*Math.PI*.63)));
                }
                for(let j=0;j<4;j++){
                    const a=vertices[j],b=vertices[j+1],tangent=unit(sub(b,a)),
                        n=unit(sub(light,vector(tangent.x*dot(light,tangent),tangent.y*dot(light,tangent),tangent.z*dot(light,tangent))));
                    for(const t of segmentFragments([a.x,a.y],[b.x,b.y],domain)){
                        const u=vector(mix(a.x,b.x,t[0]),mix(a.y,b.y,t[0]),mix(a.z,b.z,t[0])),
                            v=vector(mix(a.x,b.x,t[1]),mix(a.y,b.y,t[1]),mix(a.z,b.z,t[1])),
                            p=project(u,s.tilt),q=project(v,s.tilt);
                        let color=base.map(v=>v*.68+.28*hash(k+9,seed));
                        for(const fill of domain.positive)if(contains(fill.poly,[u.x,u.y]))
                            color=color.map((c,i)=>mix(c,fill.color[i],fill.opacity));
                        elements.push({kind:"strand",shapeId:domain.id,points:[p,q],vertices:[u,v],normal:n,
                            depth:(p.depth+q.depth)/2,color:colorString(shade(n,light,view,color,gloss)),
                            width:(.008+strength*.008)*(1-j*.13)*unitScale});
                        strands.push([u,v]);
                    }
                }
            }
        }
        if(elements.length>22000)return null;
    }
    elements.sort((a,b)=>a.depth-b.depth);
    let minX=Infinity,minY=Infinity,maxX=-Infinity,maxY=-Infinity;
    for(const e of elements)for(const p of e.points){
        minX=Math.min(minX,p.x);minY=Math.min(minY,p.y);maxX=Math.max(maxX,p.x);maxY=Math.max(maxY,p.y);
    }
    return elements.length?{elements:elements,strands:strands,domains:domains,
        bounds:{minX:minX,minY:minY,maxX:maxX,maxY:maxY}}:null;
}
