.pragma library

// Bounded geometric 3D specimen: actual sampled XYZ vertices, orthographic
// camera projection, surface normals, directional diffuse light and an
// analytic local highlight term. Painter ordering is approximate, not a
// depth-buffer renderer, physical transmission/refraction, or a solver.
var limits=Object.freeze({height:[-100,100],tilt:[0,70],lightAngle:[0,359],lightElevation:[10,85],gloss:[0,100]});
var defaults=Object.freeze({height:36,tilt:38,lightAngle:315,lightElevation:48,gloss:22});
var waterLimits=Object.freeze({speed:[10,200],amplitude:[0,100],flow:[0,100]});
var waterDefaults=Object.freeze({speed:100,amplitude:75,flow:85});
function validWaterParameter(key,value) {
    return Object.prototype.hasOwnProperty.call(waterLimits,key)&&Number.isInteger(value)
        &&value>=waterLimits[key][0]&&value<=waterLimits[key][1];
}
function normalizeWater(motion) {
    if(!motion||typeof motion!=="object"||!Object.keys(waterLimits).every(k=>validWaterParameter(k,motion[k]))
            ||!Number.isFinite(motion.phase)||motion.phase<0||motion.phase>100000)return null;
    return motion;
}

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
// Paint pigment is actual HSV, separate from geometry and finish.
function palettePigment(layer,t=.5){
    if(!layer?.paletteTint)return null;
    const tint=layer.paletteTint,base=hexRgb(tint.color);
    if(!base)return null;
    const amount=clamp(tint.brightness/100+(clamp(t,0,1)-.5)*tint.variation/50,-1,1);
    return base.map(v=>amount<0?v*(1+amount):v+(1-v)*amount);
}
function paintColor(layer) {return palettePigment(layer)||pigment(layer.tintHue,layer.tintStrength/1000,layer.strength/1000);}
function baseColor(layer) {
    const palette=palettePigment(layer);if(palette)return palette;
    if(layer.pattern==="paint")return paintColor(layer);
    if(layer.pattern==="copper")return copperColorAt(layer,0,0);
    if(animalPrint(layer.pattern))return animalBase(layer);
    const tint=layer.tintStrength/1000,rich=pigment(layer.tintHue,.85,.72);
    const natural={drips:[.72,.42,.10],wood:[.53,.32,.15],rubber:[.18,.19,.20],
        leather:[.46,.25,.16],paper:[.79,.76,.68],aluminum:[.09,.02,.12],
        "plastic-purple":[.19,.08,.25],"plastic-black":[.11,.02,.14]};
    const source=Array.isArray(layer.materialBase)&&layer.materialBase.length===3
        ?layer.materialBase:natural[layer.pattern]||[.43,.43,.43];
    return rich.map((v,i)=>mix(source[i],v,tint));
}
function glossFactor(pattern) {
    return ({rubber:.18,paper:0,leather:.48,wood:.55,"plastic-purple":.65,"plastic-black":.65,grain:.55})[pattern]??1;
}
var lightLimits=Object.freeze({azimuth:[0,359],elevation:[10,85],intensity:[0,200],distance:[40,400]});
var lightDefaults=Object.freeze({kind:"directional",color:"#FFFFFF",azimuth:315,elevation:48,intensity:100,distance:140});
function normalizeLight(source){
    if(!source||Object.keys(source).sort().join(",")!==["kind","color"].concat(Object.keys(lightLimits)).sort().join(",")
        ||!["point","directional"].includes(source.kind)||typeof source.color!=="string"||!/^#[0-9A-F]{6}$/.test(source.color)
        ||!Object.keys(lightLimits).every(k=>Number.isInteger(source[k])&&source[k]>=lightLimits[k][0]&&source[k]<=lightLimits[k][1]))return null;
    return Object.assign({},source);
}
function lightSupports(pattern){return ["grain","aluminum","plastic-purple","plastic-black","paint","wood","paper","rubber","leather","cells","speckles","scratches"].includes(pattern);}
function sourceShade(n,p,view,base,gloss,source){
    const axis=direction(source.azimuth,source.elevation),power=source.intensity/100;
    let light=axis,falloff=1;
    if(source.kind==="point"){
        const d=source.distance/100,position=vector(axis.x*d,axis.y*d,axis.z*d+.18);
        const toward=sub(position,p),r=Math.hypot(toward.x,toward.y,toward.z);
        light=unit(toward);falloff=1/(.28+r*r);
    }
    const diffuse=Math.max(0,dot(n,light)),half=unit(vector(light.x+view.x,light.y+view.y,light.z+view.z)),
        spec=diffuse>0?Math.pow(Math.max(0,dot(n,half)),mix(5,90,gloss))*gloss*.8:0;
    const ink=hexRgb(source.color);
    return base.map((c,i)=>clamp(c*.18+(c*.77*diffuse+spec)*power*falloff*ink[i],0,1));
}
function sourceInk(vertices,normals,view,pigment,gloss,source){
    const colors=vertices.map((v,i)=>sourceShade(normals[i],v,view,pigment(v),gloss,source));
    return {colors:colors.map(colorString),average:colorString([0,1,2].map(i=>(colors[0][i]+colors[1][i]+colors[2][i])/3)),normals:normals};
}
function shade(n,light,view,base,gloss) {
    const diffuse=Math.max(0,dot(n,light));
    // Analytic local Blinn-style highlight, not ray traced reflection.
    const halfVector=unit(vector(light.x+view.x,light.y+view.y,light.z+view.z));
    const spec=diffuse>0?Math.pow(Math.max(0,dot(n,halfVector)),mix(5,90,gloss))*gloss*.8:0;
    return base.map(c=>clamp(c*(.24+.77*diffuse)+spec,0,1));
}
// A local finite point light illuminates the same perfectly flat plane.
// Finish controls the strength and width of an analytic specular lobe,
// not measured paint reflectance or a physically calibrated BRDF.
function paintInk(vertices,settings,view,base,sheen,sample=null) {
    const az=settings.lightAngle*Math.PI/180,el=settings.lightElevation*Math.PI/180,r=.9;
    const lamp=vector(r*Math.cos(az),r*Math.sin(az),.25+r*Math.tan(el));
    const power=5+115*Math.pow(sheen,1.35),intensity=.94*Math.pow(sheen,1.25);
    const colors=vertices.map(p=>{
        const light=unit(sub(lamp,p)),half=unit(vector(light.x+view.x,light.y+view.y,light.z+view.z));
        const diffuse=Math.max(0,light.z),spec=intensity*Math.pow(Math.max(0,half.z),power);
        return (sample?sample(p):base).map(c=>clamp(c*(.35+.65*diffuse)+spec,0,1));
    });
    return {colors:colors.map(colorString),
        average:colorString([0,1,2].map(i=>(colors[0][i]+colors[1][i]+colors[2][i])/3)),
        normals:vertices.map(()=>vector(0,0,1))};
}
function colorString(rgb) {return "#"+rgb.map(c=>Math.round(clamp(c,0,1)*255).toString(16).padStart(2,"0")).join("");}
function fract(x) {return x-Math.floor(x);}
function triangular(x) {return 1-Math.abs(fract(x)*2-1);}
function pebble(x,y,seed) {
    const i=Math.floor(x),j=Math.floor(y);
    let first=Infinity,second=Infinity;
    for(let yy=j-1;yy<=j+1;yy++)for(let xx=i-1;xx<=i+1;xx++){
        const key=xx*131+yy*59;
        const px=xx+.17+hash(key,seed)*.66,py=yy+.17+hash(key+17,seed)*.66;
        const d=Math.hypot(x-px,y-py);
        if(d<first){second=first;first=d;}else if(d<second)second=d;
    }
    return smooth(clamp((second-first)*2.9,0,1));
}
function smoothStep(a,b,x){return smooth(clamp((x-a)/(b-a),0,1));}
function animalPrint(pattern){return ["leopard","zebra","tiger","cow"].includes(pattern);}
function colorField(pattern){return animalPrint(pattern)||pattern==="wood"||pattern==="paper"||pattern==="copper";}
function animalBase(layer) {
    const natural={leopard:[.82,.56,.28],zebra:[.94,.92,.86],tiger:[.91,.52,.10],cow:[.93,.90,.84]};
    const custom=pigment(layer.tintHue,.78,.83),t=layer.tintStrength/1000*.64;
    return natural[layer.pattern].map((v,i)=>mix(v,custom[i],t));
}
function animalColorAt(layer,x,y) {
    const theta=layer.angle*Math.PI/180,scale=layer.scale/100,d=layer.density/1000,
        variation=layer.mottle/1000,bend=layer.bend/1000,seed=layer.seed,strength=layer.strength/1000,
        u=x*Math.cos(theta)+y*Math.sin(theta),v=-x*Math.sin(theta)+y*Math.cos(theta),base=animalBase(layer);
    if(d<=0)return base;
    const dark=pigment(layer.tintHue,.25,.055+layer.tintStrength/1000*.05);
    let mark=0,inner=0;
    if(layer.pattern==="leopard"){
        const f=(2.2+d*3.3)/scale,xx=u*f,yy=v*f,ix=Math.floor(xx),iy=Math.floor(yy);
        for(let j=iy-1;j<=iy+1;j++)for(let i=ix-1;i<=ix+1;i++){
            const k=i*131+j*59;
            const dx=xx-i-.5-(hash(k,seed)-.5)*.64*variation,dy=yy-j-.5-(hash(k+9,seed)-.5)*.64*variation;
            const a=hash(k+17,seed)*Math.PI*2,px=dx*Math.cos(a)+dy*Math.sin(a),py=-dx*Math.sin(a)+dy*Math.cos(a);
            const r0=.26+.14*hash(k+25,seed),r1=r0*(.72+.40*hash(k+27,seed)),ang=Math.atan2(py/r1,px/r0);
            const radius=Math.hypot(px/r0,py/r1)/(1+.13*variation*Math.sin(ang*3+hash(k+11,seed)*6)+.08*bend*Math.sin(ang*5));
            const core=1-smoothStep(.8,1.10,radius);
            const ring=smoothStep(.44,.69,radius)*(1-smoothStep(.97,1.16,radius));
            const broken=smoothStep(-.68,-.40,Math.sin(ang*2.2+hash(k+35,seed)*6)+.30*Math.sin(ang*4));
            const filled=hash(k+53,seed)<.19;
            mark=Math.max(mark,filled?core:ring*broken);inner=Math.max(inner,filled?0:core*.68);
        }
    }else if(layer.pattern==="cow"){
        // Broad nonperiodic regions, softened only at the real patch edge.
        const f=(1.35+d*2.9)/scale,warp=bend*.22*noise(u*1.6,v*1.6,seed),
            n=.74*noise(u*f+warp,v*f,seed)+.26*noise(u*f*2.3,v*f*2.1,seed+13);
        mark=smoothStep(.45+(.10-.06*variation),.49+(.10-.06*variation),n);
    }else{
        const tiger=layer.pattern==="tiger",f=(1.7+d*(tiger?3.5:5.3))/scale;
        const warp=bend*.48*Math.sin(u*3.1+noise(u*.8,v*.8,seed)*3)
            +variation*.62*(noise(u*1.7,v*2.3,seed)-.5)
            +variation*.17*Math.sin(u*5.1+v*2.1+hash(17,seed)*6);
        const wave=Math.sin((v*f+warp)*Math.PI*2);
        const taper=tiger?.43+.58*Math.sin(u*2.5+noise(u*.7,v*.7,seed+5)*4)
            :.68*(noise(u*2.3,v*2.8,seed+5)-.5);
        mark=smoothStep(taper-.095,taper+.095,wave);
    }
    let pigmentColor=base.map((c,i)=>mix(c,c*[.74,.52,.34][i],inner*.43*strength));
    return pigmentColor.map((c,i)=>mix(c,dark[i],mark*strength));
}
// Wood is growth rings PLUS longitudinal fibres, not a regular wave grid.
function woodFields(layer,x,y) {
    const theta=layer.angle*Math.PI/180,scale=layer.scale/100,d=layer.density/1000,
        v=layer.mottle/1000,bend=layer.bend/1000,seed=layer.seed,
        u=x*Math.cos(theta)+y*Math.sin(theta),w=-x*Math.sin(theta)+y*Math.cos(theta);
    const f=(2.5+d*6.3)/scale,ku=(hash(71,seed)-.5)*2.0,kw=(hash(91,seed)-.5)*.95,
        dx=(u-ku)/.83,dy=(w-kw)/.26,dist=Math.hypot(dx,dy),knot=Math.exp(-dist*dist*.69);
    const warp=bend*.15*Math.sin(u*1.85+hash(17,seed)*6)
        +v*.28*(noise(u*.62,w*1.6,seed)-.5);
    const ringCoord=mix(w+warp,kw+dist*.30,knot*.91);
    const rings=ringCoord*f+.14*Math.sin(ringCoord*14+u*.35)+.085*noise(u*.85,w*f*3,seed+11);
    const band=.5+.5*Math.sin(rings*Math.PI*2),latewood=Math.pow(band,6.8);
    const longitudinal=.5+.5*Math.sin((w+warp*.40)*162/scale+1.9*noise(u*.65,w*19,seed+23));
    const fiber=.55*noise(u*2.0+warp*2,(w+warp*.18)*52/scale,seed+23)+.45*Math.pow(longitudinal,4);
    const fineRing=Math.pow(.5+.5*Math.sin(rings*Math.PI*2*2.7+.2*noise(u*.8,w*18,seed+5)),7);
    const pore=Math.pow(noise(u*13,(w+warp*.2)*83/scale,seed+29),5);
    return {band:band,latewood:latewood,fineRing:fineRing,fiber:fiber,pore:pore,knot:Math.exp(-dist*dist*8)+.4*Math.exp(-dist*dist*.9)*Math.pow(.5+.5*Math.sin(dist*20),6)};
}
function woodColorAt(layer,x,y) {
    const F=woodFields(layer,x,y),tint=layer.tintStrength/1000,custom=pigment(layer.tintHue,.65,.70);
    const light=[.77,.54,.30].map((v,i)=>mix(v,custom[i],tint*.28));
    const dark=[.31,.16,.065],ink=clamp(.08+.61*F.latewood+.16*F.fineRing+.28*F.fiber+.20*F.pore+.42*F.knot,0,.95);
    const contrast=layer.strength/1000;
    return light.map((c,i)=>mix(c,dark[i],ink*contrast)*(.95+.10*(F.band-.5)));
}
// Paper crinkles are a continuous, angular piecewise-planar surface from
// shared corner heights, not luminous concentric water seams.
function paperFields(layer,x,y) {
    const theta=layer.angle*Math.PI/180,scale=layer.scale/100,d=layer.density/1000,
        v=layer.mottle/1000,bend=layer.bend/1000,seed=layer.seed,
        u=x*Math.cos(theta)+y*Math.sin(theta),w=-x*Math.sin(theta)+y*Math.cos(theta),
        f=(1.3+d*2.9)/scale;
    const xx=u*f+(.45+bend*.64)*(noise(u*1.1,w*1.3,seed)-.5)+.18*bend*Math.sin(w*2.7),
        yy=w*f+(.38+bend*.58)*(noise(u*1.2,w*1.1,seed+23)-.5)+.16*bend*Math.sin(u*2.6);
    const i=Math.floor(xx),j=Math.floor(yy),a=fract(xx),b=fract(yy);
    const h=(i,j)=>.13+.74*hash(i*131+j*59,seed);
    const A=h(i,j),B=h(i+1,j),C=h(i,j+1),D=h(i+1,j+1);
    const slash=hash(i*127+j*29,seed+9)>.5;
    let z,crease;
    if(slash){
        if(a+b<1)z=A+(B-A)*a+(C-A)*b;
        else z=D+(C-D)*(1-a)+(B-D)*(1-b);
        crease=Math.abs(a+b-1);
    }else{
        if(a>b)z=A+(B-A)*a+(D-B)*b;
        else z=A+(C-A)*b+(D-C)*a;
        crease=Math.abs(a-b);
    }
    // Only significant changes of plane produce dark creases. Avoid a
    // printed regular triangulation at every arbitrary cell boundary.
    const diag=clamp(Math.abs(A+D-B-C)*1.65,0,1);
    const left=clamp(Math.abs(h(i-1,j)-2*A+B)*1.25,0,1),
        right=clamp(Math.abs(A-2*B+h(i+2,j))*1.25,0,1),
        top=clamp(Math.abs(h(i,j-1)-2*A+C)*1.25,0,1),
        bottom=clamp(Math.abs(A-2*C+h(i,j+2))*1.25,0,1);
    function ink(distance,weight){return (1-smoothStep(.004,.045+bend*.028,distance))*Math.pow(weight,1.8);}
    const creaseInk=Math.max(ink(crease,diag),ink(a,left),ink(1-a,right),ink(b,top),ink(1-b,bottom))*(.55+.45*v);
    const fiber=noise(u*17,w*62/scale,seed+17);
    return {height:z,crease:creaseInk,fiber:fiber};
}
function paperColorAt(layer,x,y) {
    const F=paperFields(layer,x,y),base=baseColor(layer),contrast=layer.strength/1000;
    const tone=.97-.18*F.crease*contrast+.045*(F.fiber-.5)+.06*(F.height-.5);
    return base.map(c=>clamp(c*tone,0,1));
}
// Original seeded mineral pigment field, not extracted game art or a
// measured metal/chemical model. Patina coverage progresses continuously,
// with oxidized brown transition and irregular turquoise surface patches.
function copperPixelStep(layer) {
    return clamp(.085*(layer.scale/100)/(0.65+layer.density/1000),.035,.30);
}
function copperColorAt(layer,x,y) {
    const scale=layer.scale/100,d=layer.density/1000,variation=layer.mottle/1000,
        strength=layer.strength/1000,seed=layer.seed,p=layer.oxidation/1000;
    if(layer.pixelArt){
        const step=copperPixelStep(layer);
        x=(Math.floor(x/step)+.5)*step;y=(Math.floor(y/step)+.5)*step;
    }
    const f=(2.7+4.0*d)/scale,u=x*f,v=y*f;
    const patch=.69*noise(u,v,seed)+.21*noise(u*2.2,v*2.2,seed+19)
        +.10*noise(u*4.8,v*4.8,seed+31);
    const threshold=patch*.82+.09;
    const green=smoothStep(threshold-.12,threshold+.16,p);
    const brown=smoothStep(threshold*.42-.08,threshold*.42+.18,p)*(1-green);
    const fine=noise(u*8.1,v*8.1,seed+43),grain=noise(u*15,v*3.7,seed+79);
    const warm=[.88,.45,.23],weathered=[.43,.245,.16],teal=[.19,.56,.46];
    const shadow=(patch-.5)*(.14+.44*variation)*strength+(fine-.5)*.14*strength+(grain-.5)*.08*strength;
    const tone=mix(.95,1.04,noise(u*.54,v*.54,seed+29));
    const custom=pigment(layer.tintHue,.75,.66),t=layer.tintStrength/1000*.55;
    return warm.map((c,i)=>clamp(mix(mix(c,weathered[i],brown),teal[i],green)*tone+shadow,0,1))
        .map((c,i)=>mix(c,custom[i],t));
}
function fieldColorAt(layer,x,y) {
    if(layer.pattern==="copper")return copperColorAt(layer,x,y);
    return animalPrint(layer.pattern)?animalColorAt(layer,x,y):layer.pattern==="wood"?woodColorAt(layer,x,y):paperColorAt(layer,x,y);
}
function profile(layer,x,y) {
    const d=layer.density/1000,v=layer.mottle/1000,scale=layer.scale/100,
        angle=layer.angle*Math.PI/180,seed=layer.seed,curve=layer.bend/1000;
    const frequency=(4+d*11)/scale;
    const u=x*Math.cos(angle)+y*Math.sin(angle),w=-x*Math.sin(angle)+y*Math.cos(angle);
    const n=noise(x*frequency,y*frequency,seed);
    if(layer.pattern==="paint"||layer.pattern==="copper"||animalPrint(layer.pattern))return 0;
    if(layer.pattern==="waves") {
        // Truly continuous multi-wave liquid surface, sampled below the mesh
        // Nyquist limit. Bend controls wavefront curl, not square cells.
        const f=(1.25+d*3.1)/scale;
        const phase=w*f*Math.PI*2+curve*1.5*Math.sin(u*f*1.1)+v*.45*(noise(u*f*.6,w*f*.6,seed)-.5);
        const primary=.5+.5*Math.sin(phase),secondary=.5+.5*Math.sin(phase*.53+u*f*.85);
        return .08+.58*primary+.12*secondary;
    }
    if(layer.pattern==="scratches")return .12+.72*Math.pow(Math.abs(Math.sin(w*frequency*4+n*v)),12);
    if(layer.pattern==="cells") {
        const step=2/((2.5+d*4.5)/scale),sy=step*.8660254,row=Math.round(y/sy);
        let closest=Infinity;
        for(let r=row-1;r<=row+1;r++){
            const origin=r%2?step/2:0,col=Math.round((x-origin)/step);
            closest=Math.min(closest,Math.hypot(x-(col*step+origin),y-r*sy));
        }
        return (.5+.5*Math.cos(Math.PI*Math.min(1,closest/(step*.62))))*(.88+.12*n*v);
    }
    if(layer.pattern==="drips") {
        // Smooth union of elongated Gaussian heads and sagging tails. No
        // sharp tile boundary: viscosity is represented by actual flowing
        // height geometry, not an optical/fluid simulation.
        const f=(1.25+d*3.1)/scale,uu=u*f,ww=w*f,i=Math.floor(uu),j=Math.floor(ww);
        let remaining=1;
        for(let a=i-1;a<=i+1;a++)for(let b=j-1;b<=j+1;b++){
            const k=a*131+b*59;
            const du=uu-a-.34-(hash(k,seed)-.5)*v*.45,
                dv=ww-b-.5-(hash(k+17,seed)-.5)*v*.38;
            const width=.17+hash(k+8,seed)*.12, length=.23+curve*.30;
            const head=Math.exp(-Math.pow(du/.29,2)-Math.pow(dv/width,2));
            const tail=Math.exp(-Math.pow((du-length*.75)/(length+.18),2)
                -Math.pow((dv-curve*.18*Math.sin(du*2.5))/(width*.62),2))*.65;
            remaining*=1-Math.min(.96,Math.max(0,head*.82+tail*.48));
        }
        return .06+.94*(1-remaining);
    }
    if(layer.pattern==="wood") {
        const F=woodFields(layer,x,y);// Keep microfibres in pigment rather than aliasing them as
        // exaggerated height. Broad growth bands carry the real relief.
        return .13+.17*F.band+.045*F.knot;
    }
    if(layer.pattern==="rubber") {
        const f=(7+d*12)/scale;
        return .09+.24*Math.pow(noise(x*f,y*f,seed),2)*(.65+v*.35);
    }
    if(layer.pattern==="aluminum") {
        const f=(9+d*17)/scale;
        return .03+.10*Math.pow(.5+.5*Math.sin(w*f*Math.PI*2+v*noise(u*.8,w*f,seed)),6);
    }
    if(layer.pattern==="leather") {
        const f=(2.8+d*6.2)/scale;
        const uu=u*f+curve*.55*(noise(u*1.2,w*1.5,seed)-.5),
            ww=w*f+curve*.55*(noise(u*1.7,w*1.1,seed+13)-.5);
        const cells=pebble(uu,ww,seed);
        const crease=Math.pow(Math.abs(Math.sin((w+curve*.22*Math.sin(u*3))*8)),12);
        return .06+.69*cells*(1-v*.18*crease)+.13*noise(uu*3,ww*3,seed+19);
    }
    if(layer.pattern==="paper")return paperFields(layer,x,y).height;
    if(layer.pattern==="speckles")return Math.pow(n,3)*(.65+.35*v);
    if(layer.pattern==="fibers")return n*.025;
    return n*(.6+v*.4);
}
// Travelling water surface: analytic superposition of continuous
// moving waves with crossed components and time-varying normals. This
// is a geometric surface model; it does not solve fluid volume, mass
// transport, refraction, splashes, or interaction with obstacles.
function waterProfile(layer,x,y,motion) {
    const angle=layer.angle*Math.PI/180,scale=layer.scale/100,
        u=x*Math.cos(angle)+y*Math.sin(angle),w=-x*Math.sin(angle)+y*Math.cos(angle),
        d=layer.density/1000,curve=layer.bend/1000,variation=layer.mottle/1000,
        f=(1.18+d*2.2)/scale,flow=motion.flow/100,amplitude=motion.amplitude/100,
        phase=motion.phase*Math.PI*2,spatial=w*f*Math.PI*2,
        warp=curve*.75*Math.sin(u*f*1.3)+variation*.4*(noise(u*f*.7,w*f*.7,layer.seed)-.5);
    // Independent counter-travelling and crosswise components are a
    // continuous, bounded surface; Flow changes the directional balance.
    const a=Math.sin(spatial+warp-phase*.72);
    const b=Math.sin(spatial*.57+u*f*1.3+phase*.43);
    const c=Math.sin((w*.34-u*.46)*f*Math.PI*2-phase*.31);
    return amplitude*(.5+.31*mix(b,a,flow)+.13*b+.06*c);
}
// Hold the camera frame steady while the water moves.
function movingBounds(bounds,x0,y0,x1,y1,z0,z1,tilt){
    for(const x of [x0,x1])for(const y of [y0,y1])for(const z of [z0,z1]){
        const p=project(vector(x,y,z),tilt);
        bounds.minX=Math.min(bounds.minX,p.x);bounds.maxX=Math.max(bounds.maxX,p.x);
        bounds.minY=Math.min(bounds.minY,p.y);bounds.maxY=Math.max(bounds.maxY,p.y);
    }
}
// Negative fibers are recessed directional grooves in the actual
// substrate, not physically impossible hairs extending through a sheet.
function reliefProfile(layer,x,y,depth) {
    if(depth>=0||layer.pattern!=="fibers")return profile(layer,x,y);
    const angle=layer.angle*Math.PI/180,scale=layer.scale/100,
        u=x*Math.cos(angle)+y*Math.sin(angle),w=-x*Math.sin(angle)+y*Math.cos(angle),
        d=layer.density/1000,variation=layer.mottle/1000,curve=layer.bend/1000;
    const frequency=(2+d*4)/scale;
    const warped=w+curve*.11*Math.sin(u*4)+variation*.05*(noise(u*2,w*2,layer.seed)-.5);
    return Math.pow(.5+.5*Math.cos(warped*frequency*Math.PI*2),3);
}
function makeNormalSampler(heightAt,epsilon) {
    const cache=new Map();
    return (x,y)=>{
        const key=Math.round(x*1000000)+","+Math.round(y*1000000);
        if(cache.has(key))return cache.get(key);
        const dx=(heightAt(x+epsilon,y)-heightAt(x-epsilon,y))/(2*epsilon),
            dy=(heightAt(x,y+epsilon)-heightAt(x,y-epsilon))/(2*epsilon);
        const n=unit(vector(-dx,-dy,1));cache.set(key,n);return n;
    };
}
function smoothInk(vertices,normalAt,light,view,color,gloss,sample=null) {
    const normals=vertices.map(v=>normalAt(v.x,v.y));
    const inks=normals.map((n,i)=>shade(n,light,view,sample?sample(vertices[i]):color,gloss));
    const average=[0,1,2].map(i=>(inks[0][i]+inks[1][i]+inks[2][i])/3);
    return {colors:inks.map(colorString),average:colorString(average),normals:normals};
}
// The same native color field is sampled at actual mesh vertices. Flat
// animal print has no fur height; wood/paper use their own real normals.
function fieldInk(vertices,normalAt,light,view,layer,gloss,coordinates,mixes) {
    const normals=vertices.map(v=>normalAt(v.x,v.y));
    const colors=vertices.map((p,i)=>{
        const uv=coordinates(p);
        let color=fieldColorAt(layer,uv[0],uv[1]);
        if(layer.pattern==="wood"){
            // Antialias fine longitudinal pigment at mesh sampling scale.
            const a=fieldColorAt(layer,uv[0],uv[1]-.013),b=fieldColorAt(layer,uv[0],uv[1]+.013);
            color=color.map((c,i)=>(a[i]+2*c+b[i])/4);
        }
        for(const q of mixes||[])color=color.map((c,j)=>mix(c,q.color[j],q.opacity));
        return shade(normals[i],light,view,color,gloss);
    });
    return {colors:colors.map(colorString),average:colorString([0,1,2].map(i=>(colors[0][i]+colors[1][i]+colors[2][i])/3)),normals:normals};
}
function validLayer(layer) {
    const ranges={density:[0,1000],strength:[0,1000],mottle:[0,1000],angle:[0,359],opacity:[0,1000],
        scale:[25,300],bend:[0,1000],seed:[0,9999],tintHue:[0,359],tintStrength:[0,1000]};
    return !!layer&&["grain","fibers","waves","cells","speckles","scratches","drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black","paint","leopard","zebra","tiger","cow","copper"].includes(layer.pattern)
        &&(!layer.paletteTint||(["aluminum","plastic-purple","plastic-black","paint"].includes(layer.pattern)&&hexRgb(layer.paletteTint.color)&&Number.isInteger(layer.paletteTint.brightness)&&layer.paletteTint.brightness>=-70&&layer.paletteTint.brightness<=70&&Number.isInteger(layer.paletteTint.variation)&&layer.paletteTint.variation>=0&&layer.paletteTint.variation<=40))
        &&(layer.pattern!=="copper"||Number.isInteger(layer.oxidation)&&layer.oxidation>=0&&layer.oxidation<=1000&&typeof layer.pixelArt==="boolean")
        &&Object.keys(ranges).every(key=>Number.isInteger(layer[key])&&layer[key]>=ranges[key][0]&&layer[key]<=ranges[key][1]);
}
function buildScene(layer,settings,motion,lightSource=null,compactLightPreview=false) {
    const s=normalize(settings),source=lightSource===null?null:normalizeLight(lightSource);
    if(!s||!validLayer(layer)||(lightSource!==null&&(!source||!lightSupports(layer.pattern))))return null;
    const depth=layer.pattern==="paint"||layer.pattern==="copper"||animalPrint(layer.pattern)?0:s.height/100*.85,gloss=s.gloss/100*glossFactor(layer.pattern)*(layer.pattern==="copper"?mix(1,.31,layer.oxidation/1000):1),light=direction(s.lightAngle,s.lightElevation),
        view=direction(90,90-s.tilt),base=baseColor(layer),strength=layer.strength/1000;
    const fluid=["waves","drips"].includes(layer.pattern),water=layer.pattern==="waves"?normalizeWater(motion):null;
    if(motion&&layer.pattern==="waves"&&!water)return null;
    const width=2.8,length=1.8,
        nx=source&&compactLightPreview?16:water?42:fluid||colorField(layer.pattern)?80:48,
        ny=source&&compactLightPreview?12:water?28:fluid||colorField(layer.pattern)?52:32,points=[],elements=[];
    function heightAt(x,y){return depth*strength*(layer.density>0?(water?waterProfile(layer,x,y,water):reliefProfile(layer,x,y,depth)):0);}
    const normalAt=makeNormalSampler(heightAt,Math.min(width/nx,length/ny)*.22);
    for(let j=0;j<=ny;j++) {
        const row=[];
        for(let i=0;i<=nx;i++) {
            const x=(i/nx-.5)*width,y=(j/ny-.5)*length;
            const z=heightAt(x,y);
            row.push(vector(x,y,z));
        }
        points.push(row);
    }
    function triangle(a,b,c,smoothTop) {
        const vertices=[a,b,c],n=normal(a,b,c),pts=vertices.map(v=>project(v,s.tilt));
        const sample=layer.paletteTint?p=>palettePigment(layer,p.y/length+.5):null;
        const ink=source?sourceInk(vertices,vertices.map(v=>smoothTop?normalAt(v.x,v.y):n),view,
            p=>sample?sample(p):colorField(layer.pattern)?fieldColorAt(layer,p.x,p.y):base,
            layer.pattern==="paint"?layer.mottle/1000:gloss,source):
            smoothTop?(layer.pattern==="paint"?paintInk(vertices,s,view,base,layer.mottle/1000,sample):colorField(layer.pattern)?fieldInk(vertices,normalAt,light,view,layer,gloss,p=>[p.x,p.y],[]):smoothInk(vertices,normalAt,light,view,base,gloss,sample)):null;
        elements.push({kind:"facet",points:pts,vertices:vertices,normal:n,
            depth:(pts[0].depth+pts[1].depth+pts[2].depth)/3,
            color:ink?ink.average:colorString(shade(n,light,view,base,gloss)),
            vertexColors:ink?ink.colors:null,smoothNormals:ink?ink.normals:null});
    }
    for(let j=0;j<ny;j++)for(let i=0;i<nx;i++){
        const a=points[j][i],b=points[j][i+1],c=points[j+1][i+1],d=points[j+1][i];
        triangle(a,b,c,true);triangle(a,c,d,true);
    }
    // Four visible thickness faces on the specimen, actual side geometry.
    function side(a,b) {
        const bottom=Math.min(0,layer.density>0?depth*strength:0)-.065;
        const lowerA=vector(a.x,a.y,bottom),lowerB=vector(b.x,b.y,bottom);
        triangle(a,lowerA,lowerB);triangle(a,lowerB,b);
    }
    for(let i=0;i<nx;i++){side(points[0][i+1],points[0][i]);side(points[ny][i],points[ny][i+1]);}
    for(let j=0;j<ny;j++){side(points[j][0],points[j+1][0]);side(points[j+1][nx],points[j][nx]);}
    const strands=[];
    if(depth>0&&layer.pattern==="fibers"&&layer.density>0&&layer.strength>0) {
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
    const bounds={minX:minX,minY:minY,maxX:maxX,maxY:maxY};
    if(water)movingBounds(bounds,-width/2,-length/2,width/2,length/2,
        Math.min(0,depth*strength)-.065,Math.max(0,depth*strength),s.tilt);
    return {elements:elements,points:points,strands:strands,bounds:bounds,waterPhase:water?water.phase:null};
}

// Shape/Form inspection: clip the underlying XY surface before assigning Z
// and projecting. No screen-space cut of a rectangular relief image.
function contour(x,y,w,h,shape,polygonFn,quadraticRadius,starFn) {
    if(!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0)return [];
    let points=[];
    if(shape.starPoints>0) {
        if(typeof starFn!=="function")return [];
        points=starFn(w,h,shape.starPoints,shape.starInner,shape.starCurved!==false);
    } else if(shape.ellipse===true) {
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
// Partition a small concave wedge into convex ears, preserving every
// sampled boundary edge. The central valley polygon stays one convex
// piece; this avoids hundreds of narrow fans through every interior
// mesh cell at high point counts.
function convexPieces(poly) {
    if(!usable(poly))return [];
    function convex(p){return p.every((v,i)=>signedEdge(p[(i+p.length-1)%p.length],v,p[(i+1)%p.length])>=-1e-10);}
    if(convex(poly))return [{poly:poly,bounds:bounds2(poly)}];
    const remains=poly.slice(),out=[];
    while(remains.length>3){
        let found=false;
        for(let i=0;i<remains.length;i++){
            const prev=(i+remains.length-1)%remains.length,next=(i+1)%remains.length,
                a=remains[prev],b=remains[i],c=remains[next],turn=signedEdge(a,b,c);
            if(Math.abs(turn)<1e-12){remains.splice(i,1);found=true;break;}
            if(turn<=0)continue;
            const tri=[a,b,c];
            if(!usable(tri)||remains.some((p,j)=>j!==prev&&j!==i&&j!==next&&contains(tri,p)))continue;
            out.push({poly:tri,bounds:bounds2(tri)});
            remains.splice(i,1);found=true;break;
        }
        if(!found)return null;
    }
    if(usable(remains))out.push({poly:remains,bounds:bounds2(remains)});
    return out;
}
// Shared Star outlines are radial from the original normalized origin.
// Their affine-scaled tips average to that exact origin even for odd
// point counts. Valley polygon plus true curved-sector ears partition
// the silhouette; no convex hull or screen-space cover substitute.
function prepareDomain(poly,geometry) {
    if(!usable(poly))return null;
    const prepared={poly:poly,bounds:bounds2(poly)};
    if(!geometry||!geometry.starPoints)return prepared;
    const count=geometry.starPoints,step=geometry.starCurved===false?2:16;
    if(poly.length!==count*step)return null;
    let center=[0,0];
    const valleys=[];
    for(let i=0;i<poly.length;i+=step){
        center[0]+=poly[i][0]/count;center[1]+=poly[i][1]/count;
        valleys.push(poly[i+step/2]);
    }
    const pieces=convexPieces(valleys);
    if(!pieces)return null;
    for(let i=0;i<count;i++){
        const wedge=[];
        for(let j=-step/2;j<=step/2;j++)wedge.push(poly[(i*step+j+poly.length)%poly.length]);
        const convex=convexPieces(wedge);
        if(!convex)return null;
        pieces.push(...convex);
    }
    if(!pieces.length||Math.abs(pieces.reduce((sum,f)=>sum+area(f.poly),0)-area(poly))>Math.max(1e-8,area(poly)*1e-6))return null;
    return Object.assign(prepared,{pieces:pieces,center:center});
}
function preparedContains(prepared,p) {
    const b=prepared.bounds;
    if(p[0]<b.minX-1e-8||p[0]>b.maxX+1e-8||p[1]<b.minY-1e-8||p[1]>b.maxY+1e-8)return false;
    if(!prepared.pieces)return contains(prepared.poly,p);
    const point={minX:p[0]-1e-8,maxX:p[0]+1e-8,minY:p[1]-1e-8,maxY:p[1]+1e-8};
    return prepared.pieces.some(f=>overlaps(point,f.bounds)&&contains(f.poly,p));
}
function preparedIntersection(poly,prepared) {
    const b=bounds2(poly);
    if(!overlaps(b,prepared.bounds))return [];
    const pieces=prepared.pieces||[prepared],out=[];
    for(const piece of pieces){
        if(!overlaps(b,piece.bounds))continue;
        const clip=poly.every(p=>contains(piece.poly,p))?poly:intersect(poly,piece.poly);
        if(usable(clip))out.push(clip);
    }
    return out;
}
function preparedSubtract(poly,prepared) {
    if(!overlaps(bounds2(poly),prepared.bounds))return [poly];
    let fragments=[poly];
    for(const piece of prepared.pieces||[prepared]){
        const next=[];
        for(const f of fragments) {
            if(!overlaps(bounds2(f),piece.bounds)||!usable(intersect(f,piece.poly)))next.push(f);
            else if(!f.every(p=>contains(piece.poly,p)))next.push(...subtract(f,piece.poly));
        }
        if(next.length>256)return null;
        fragments=next;if(!fragments.length)break;
    }
    return fragments;
}
function hexRgb(hex) {
    if(typeof hex!=="string"||!/^#[0-9a-f]{6}$/i.test(hex))return null;
    return [1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255);
}
function makeDomains(shapes,bounds,completeForm,polygonFn,holeBoundsFn,starFn) {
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
            starPoints:shape.starPoints||0,starInner:shape.starInner||453,starCurved:shape.starCurved!==false,
            cornerRadius:(shape.cornerRadius||0)*worldScale,chamferCut:(shape.chamferCut||0)*worldScale};
        const outer=prepareDomain(contour(x,y,w,h,geometry,polygonFn,false,starFn),geometry);
        if(!outer)return null;
        const domain={id:shape.id,centerX:cx,centerY:cy,x:x,y:y,width:w,height:h,worldScale:worldScale,
            outer:outer,holes:[],positive:[]};
        if(completeForm) {
            for(const hole of shape.negativeHoles||[]) {
                const b=holeBoundsFn(hole,w,h);
                const g={ellipse:hole.kind==="ellipse",polygonSides:hole.kind==="polygon"?hole.polygonSides||6:0,
                    starPoints:hole.kind==="star"?hole.starPoints||4:0,starInner:hole.starInner||453,starCurved:hole.starCurved!==false,
                    cornerRadius:["radius","rounded"].includes(hole.kind)?b.radius:0,
                    chamferCut:hole.kind==="chamfer"?b.cut:0};
                let outline=contour(x+b.x,y+b.y,b.width,b.height,g,polygonFn,true,starFn);
                if(b.angle){
                    const cx=x+b.x+b.width/2,cy=y+b.y+b.height/2,co=Math.cos(b.angle),si=Math.sin(b.angle);
                    outline=outline.map(p=>[cx+(p[0]-cx)*co-(p[1]-cy)*si,cy+(p[0]-cx)*si+(p[1]-cy)*co]);
                }
                const poly=prepareDomain(outline,g);
                if(!poly)return null; // never paint through an unrepresentable hole
                domain.holes.push(poly);
            }
            for(const positive of shape.positiveLayers||[]) {
                const color=hexRgb(positive.color);
                if(!color||positive.opacity===0)continue;
                const ix=w*positive.insetX/1000,iy=h*positive.insetY/1000,inset=Math.min(ix,iy);
                const pw=w-2*ix,ph=h-2*iy,shortest=Math.min(pw,ph),mode=positive.contour||"inherit";
                if(pw<=0||ph<=0)continue;
                // Mirrors CreationStationPositiveRenderer's exact local
                // contour choice, inherited inset or independent parameters.
                const g=mode==="inherit"?Object.assign({},geometry,{
                    cornerRadius:Math.max(0,geometry.cornerRadius-inset),
                    chamferCut:Math.max(0,geometry.chamferCut-(2-Math.SQRT2)*inset)
                }):{ellipse:mode==="ellipse",polygonSides:mode==="polygon"?positive.sides||6:0,
                    starPoints:mode==="star"?positive.starPoints||4:0,starInner:positive.starInner||453,
                    starCurved:positive.starCurved!==false,
                    cornerRadius:mode==="radius"?shortest*(positive.radius??150)/1000:0,
                    chamferCut:mode==="chamfer"?shortest*(positive.cut??150)/1000:0};
                const poly=prepareDomain(contour(x+w*(positive.centerX??500)/1000-pw/2,y+h*(positive.centerY??500)/1000-ph/2,pw,ph,g,polygonFn,false,starFn),g);
                if(!poly)return null;
                domain.positive.push(Object.assign(poly,{color:color,opacity:positive.opacity/1000}));
            }
        }
        domains.push(domain);
    }
    return domains;
}
function domainContains(domain,p) {
    return preparedContains(domain.outer,p)&&!domain.holes.some(h=>preparedContains(h,p));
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
function preparedIntervals(a,b,prepared) {
    const segment={minX:Math.min(a[0],b[0]),maxX:Math.max(a[0],b[0]),minY:Math.min(a[1],b[1]),maxY:Math.max(a[1],b[1])};
    if(!overlaps(segment,prepared.bounds))return [];
    const ranges=[];
    for(const piece of prepared.pieces||[prepared]){
        if(!overlaps(segment,piece.bounds))continue;
        const hit=segmentInterval(a,b,piece.poly);if(hit)ranges.push(hit);
    }
    ranges.sort((a,b)=>a[0]-b[0]);
    const merged=[];
    for(const r of ranges){
        const last=merged[merged.length-1];
        if(last&&r[0]<=last[1]+1e-8)last[1]=Math.max(last[1],r[1]);
        else merged.push(r.slice());
    }
    return merged;
}
function segmentFragments(a,b,domain) {
    let intervals=preparedIntervals(a,b,domain.outer);
    for(const hole of domain.holes)for(const hit of preparedIntervals(a,b,hole)){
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
function positiveStrandIntervals(a,b,domain) {
    const visible=segmentFragments(a,b,domain),out=[];
    const boundaries=[];
    for(const fill of domain.positive)for(const interval of preparedIntervals(a,b,fill))boundaries.push(interval[0],interval[1]);
    boundaries.sort((a,b)=>a-b);
    for(const range of visible){
        const cuts=[range[0],...boundaries.filter(t=>t>range[0]+1e-8&&t<range[1]-1e-8),range[1]];
        for(let i=1;i<cuts.length;i++)if(cuts[i]-cuts[i-1]>1e-8)out.push([cuts[i-1],cuts[i]]);
    }
    return out;
}
function clipTriangle(tri,domain,base) {
    let fragments=preparedIntersection(tri,domain.outer);
    for(const hole of domain.holes){
        const next=[];
        for(const f of fragments) {
            const rest=preparedSubtract(f,hole);
            if(!rest)return null;
            next.push(...rest);
        }
        if(next.length>256)return null;
        fragments=next;
    }
    let colored=fragments.map(poly=>({poly:poly,color:base,mixes:[]}));
    // Positive fills follow their actual authored contours, including
    // independently chosen concave stars, and ordinary opacity.
    for(const layer of domain.positive){
        const next=[];
        for(const f of colored){
            const inside=preparedIntersection(f.poly,layer);
            if(!inside.length){next.push(f);continue;}
            const color=f.color.map((c,i)=>mix(c,layer.color[i],layer.opacity)),mixes=f.mixes.concat([{color:layer.color,opacity:layer.opacity}]);
            for(const poly of inside)next.push({poly:poly,color:color,mixes:mixes});
            const outside=preparedSubtract(f.poly,layer);
            if(!outside)return null;
            for(const poly of outside)next.push({poly:poly,color:f.color,mixes:f.mixes});
        }
        if(next.length>256)return null;
        colored=next;
    }
    return colored;
}
function buildAssembly(layer,settings,domains,motion,lightSource=null) {
    const s=normalize(settings),source=lightSource===null?null:normalizeLight(lightSource);
    if(!s||!validLayer(layer)||!Array.isArray(domains)||!domains.length||(lightSource!==null&&(!source||!lightSupports(layer.pattern))))return null;
    const elements=[],strands=[],base=baseColor(layer),light=direction(s.lightAngle,s.lightElevation),
        view=direction(90,90-s.tilt),gloss=s.gloss/100*glossFactor(layer.pattern)*(layer.pattern==="copper"?mix(1,.31,layer.oxidation/1000):1),strength=layer.strength/1000;
    // Budget the grid across all registered shapes; the default swatch
    // renderer remains exact. Independent shape proportions stay physical.
    const water=layer.pattern==="waves"?normalizeWater(motion):null;
    if(motion&&layer.pattern==="waves"&&!water)return null;
    const grid=Math.max(14,Math.round((water?30:colorField(layer.pattern)?56:40)/Math.sqrt(domains.length)));
    const stable={minX:Infinity,minY:Infinity,maxX:-Infinity,maxY:-Infinity};
    for(const domain of domains) {
        const width=domain.width,height=domain.height,depth=layer.pattern==="paint"||layer.pattern==="copper"||animalPrint(layer.pattern)?0:s.height/100*Math.min(.85,96*domain.worldScale),
            unitScale=Math.max(.05,domain.worldScale/(2.8/320));
        const nx=Math.max(6,Math.round(grid*width/Math.max(width,height))),
            ny=Math.max(6,Math.round(grid*height/Math.max(width,height)));
        function heightAt(x,y) {
            const u=(x-domain.centerX)/unitScale,v=(y-domain.centerY)/unitScale;
            return depth*strength*(layer.density>0?(water?waterProfile(layer,u,v,water):reliefProfile(layer,u,v,depth)):0);
        }
        const normalAt=makeNormalSampler(heightAt,Math.min(width/nx,height/ny)*.22);
        function face(a,b,c,color,kind,mixes) {
            const vertices=[a,b,c],n=normal(a,b,c),pts=vertices.map(v=>project(v,s.tilt));
            const sample=layer.paletteTint?p=>{
                let c=palettePigment(layer,(p.y-domain.y)/height);
                for(const q of mixes||[])c=c.map((v,i)=>mix(v,q.color[i],q.opacity));
                return c;
            }:null;
            const ink=source?sourceInk(vertices,vertices.map(v=>kind==="facet"?normalAt(v.x,v.y):n),view,p=>{
                if(sample)return sample(p);
                let c=colorField(layer.pattern)?fieldColorAt(layer,(p.x-domain.centerX)/unitScale,(p.y-domain.centerY)/unitScale):color;
                if(colorField(layer.pattern))for(const q of mixes||[])c=c.map((v,i)=>mix(v,q.color[i],q.opacity));
                return c;
            },layer.pattern==="paint"?layer.mottle/1000:gloss,source):kind==="facet"?(layer.pattern==="paint"?paintInk(vertices,s,view,color,layer.mottle/1000,sample):colorField(layer.pattern)?fieldInk(vertices,normalAt,light,view,layer,gloss,p=>[(p.x-domain.centerX)/unitScale,(p.y-domain.centerY)/unitScale],mixes):smoothInk(vertices,normalAt,light,view,color,gloss,sample)):null;
            elements.push({kind:kind||"facet",shapeId:domain.id,points:pts,vertices:vertices,normal:n,
                depth:(pts[0].depth+pts[1].depth+pts[2].depth)/3,
                color:ink?ink.average:colorString(shade(n,light,view,color,gloss)),pigment:colorString(color),
                vertexColors:ink?ink.colors:null,smoothNormals:ink?ink.normals:null});
        }
        function surfacePoint(p) {return vector(p[0],p[1],heightAt(p[0],p[1]));}
        for(let j=0;j<ny;j++)for(let i=0;i<nx;i++){
            const x=domain.x+width*i/nx,y=domain.y+height*j/ny,xx=x+width/nx,yy=y+height/ny;
            for(const tri of [[[x,y],[xx,y],[xx,yy]],[[x,y],[xx,yy],[x,yy]]]){
                const clipped=clipTriangle(tri,domain,base);
                if(!clipped)return null;
                for(const f of clipped) {
                    const a=surfacePoint(f.poly[0]);
                    for(let k=1;k+1<f.poly.length;k++)face(a,surfacePoint(f.poly[k]),surfacePoint(f.poly[k+1]),f.color,"facet",f.mixes);
                }
                if(elements.length>18000)return null;
            }
        }
        // Shallow outer thickness is actual geometry; an aperture crossing
        // an outer edge removes the corresponding side segment as well.
        const outer=domain.outer.poly;
        if(water)movingBounds(stable,domain.x,domain.y,domain.x+width,domain.y+height,
            Math.min(0,depth*strength)-.065*unitScale,Math.max(0,depth*strength),s.tilt);
        for(let i=0;i<outer.length;i++){
            const p=outer[i],q=outer[(i+1)%outer.length];
            // Split against holes while retaining this exact boundary.
            const intervals=segmentFragments(p,q,domain);
            for(const t of intervals){
                const a=surfacePoint([mix(p[0],q[0],t[0]),mix(p[1],q[1],t[0])]),
                    b=surfacePoint([mix(p[0],q[0],t[1]),mix(p[1],q[1],t[1])]);
                const bottom=Math.min(0,layer.density>0?depth*strength:0)-.065*unitScale;
                const c=vector(a.x,a.y,bottom),d=vector(b.x,b.y,bottom);
                face(a,d,c,base,"side");face(a,b,d,base,"side");
            }
        }
        if(depth>0&&layer.pattern==="fibers"&&layer.density>0&&layer.strength>0){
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
                    for(const t of positiveStrandIntervals([a.x,a.y],[b.x,b.y],domain)){
                        const u=vector(mix(a.x,b.x,t[0]),mix(a.y,b.y,t[0]),mix(a.z,b.z,t[0])),
                            v=vector(mix(a.x,b.x,t[1]),mix(a.y,b.y,t[1]),mix(a.z,b.z,t[1])),
                            p=project(u,s.tilt),q=project(v,s.tilt);
                        let color=base.map(v=>v*.68+.28*hash(k+9,seed));
                        for(const fill of domain.positive)if(preparedContains(fill,[(u.x+v.x)/2,(u.y+v.y)/2]))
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
    const bounds=water?stable:{minX:minX,minY:minY,maxX:maxX,maxY:maxY};
    return elements.length?{elements:elements,strands:strands,domains:domains,
        bounds:bounds,waterPhase:water?water.phase:null}:null;
}
