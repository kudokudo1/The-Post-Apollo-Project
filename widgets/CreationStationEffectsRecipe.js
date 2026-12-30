// Bounded local visual/audio source composition, not a live event target.
// v2 is the exact old steady Glow + immediate-pulse behavior. v3 adds
// timed stage windows and typed Light / actual Distortion source layers.
const defaults={version:2,glow:{enabled:true,color:"#00FFFF",opacity:550,spread:10},
    flash:{enabled:false,color:"#FFD94A",opacity:400,durationMs:450},
    glitter:{enabled:false,color:"#FF00FF",opacity:700,count:5,durationMs:650},
    sound:{enabled:false,tone:"hover",atMs:150},wear:{enabled:false,material:"plastic",startMs:0,exposureSteps:3,stepMs:180}};
const legacyLimits={glow:{opacity:[0,1000],spread:[1,20]},
    flash:{opacity:[0,700],durationMs:[300,1500]},glitter:{opacity:[0,1000],count:[1,10],durationMs:[300,1800]},sound:{atMs:[0,1500]},wear:{startMs:[0,1500],exposureSteps:[1,12],stepMs:[80,500]}};
const limits={glow:{opacity:[0,1000],spread:[1,20],startMs:[0,5000],durationMs:[0,5000]},
    flash:{opacity:[0,700],durationMs:[300,1500],startMs:[0,5000]},glitter:{opacity:[0,1000],count:[1,10],durationMs:[300,1800],startMs:[0,5000]},
    sound:{atMs:[0,5000]},wear:{startMs:[0,5000],exposureSteps:[1,12],stepMs:[80,500]},
    light:{startMs:[0,5000],durationMs:[100,5000],azimuth:[0,359],elevation:[10,85],intensity:[0,200],distance:[40,400]},
    distortion:{startMs:[0,5000],durationMs:[100,5000],strength:[0,1000],frequency:[1,12],centerX:[0,1000],centerY:[0,1000]}};
const lightDefault={enabled:false,kind:"directional",color:"#FFFFFF",startMs:0,durationMs:900,azimuth:315,elevation:48,intensity:100,distance:140};
const distortionDefault={enabled:false,kind:"ripple",easing:"smooth",startMs:0,durationMs:900,strength:500,frequency:4,centerX:500,centerY:500};
function clone(v){return JSON.parse(JSON.stringify(v));}
function initial(){return clone(defaults);}
function keys(v,k){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).length===k.length&&k.every(x=>Object.prototype.hasOwnProperty.call(v,x));}
function upgrade(v){
    if(v.version===3)return clone(v);
    const next=clone(v);next.version=3;
    next.glow.startMs=0;next.glow.durationMs=0;
    next.flash.startMs=0;next.glitter.startMs=0;next.light=clone(lightDefault);next.distortion=clone(distortionDefault);next.motion=null;
    return next;
}
function layer(v,id){return upgrade(v)[id];}
function windowFor(v,id){
    const e=v[id];if(!e?.enabled)return null;
    if(id==="wear")return [e.startMs,e.startMs+2*e.exposureSteps*e.stepMs];
    if(id==="sound")return [e.atMs,e.atMs+100];
    if(id==="glow"&&e.durationMs===0)return null;
    return [e.startMs||0,(e.startMs||0)+e.durationMs];
}
function faceOverlap(v){
    // One physical material face cannot simultaneously be replaced by
    // independent relief, aging and UV snapshot renderers. Their windows may
    // touch, not overlap; emission/flash/glitter/sound may overlap freely.
    const windows=["light","distortion","wear"].map(id=>windowFor(v,id)).filter(Boolean);
    return windows.some((a,i)=>windows.slice(i+1).some(b=>a[0]<b[1]&&b[0]<a[1]));
}
function validMotion(m){
    if(m===null)return true;
    if(!keys(m,["recipe","origin"]))return false;
    const r=m.recipe,t=["opacity","scale","x","y","rotation"],bounds={opacity:[0,1000],scale:[100,2000],x:[-1000,1000],y:[-1000,1000],rotation:[-360,360]};
    if(!keys(r,["version","durationMs","tracks"])||r.version!==1||!Number.isInteger(r.durationMs)||r.durationMs<100||r.durationMs>5000||!keys(r.tracks,t))return false;
    if(!t.every(id=>{const rows=r.tracks[id];return Array.isArray(rows)&&rows.length>=2&&rows.length<=12&&rows[0].time===0&&rows[rows.length-1].time===1000&&rows.every((k,i)=>keys(k,["time","value","easing"])&&Number.isInteger(k.time)&&k.time>=0&&k.time<=1000&&(!i||k.time>rows[i-1].time)&&Number.isInteger(k.value)&&k.value>=bounds[id][0]&&k.value<=bounds[id][1]&&["linear","in-quad","out-cubic","in-out-quad","hold"].includes(k.easing));}))return false;
    const o=m.origin;
    return o===null||(keys(o,["id","event","sourceRevision","configRevision"])&&["sway-default","sway-crt","sway-inherit"].includes(o.id)&&["open","close","move","resize"].includes(o.event)&&!(o.id==="sway-crt"&&["open","close"].includes(o.event))&&o.sourceRevision==="6592ad5f"&&o.configRevision==="2a6e0bf4");
}
function valid(v){
    if(!v||![2,3].includes(v.version))return false;
    const spec=v.version===2?legacyLimits:limits;
    if(!keys(v,["version"].concat(Object.keys(spec),v.version===3?["motion"]:[])))return false;
    if(!Object.keys(spec).every(id=>{
        const e=v[id],bounds=spec[id];
        const fields=id==="sound"?["tone"]:id==="wear"?["material"]:id==="light"?["kind","color"]:id==="distortion"?["kind","easing"]:["color"];
        const valueOk=id==="sound"?["hover","press"].includes(e?.tone):id==="wear"?["plastic","fur"].includes(e?.material):
            id==="distortion"?["glitch","ripple","twist","burst","manifest"].includes(e?.kind)&&["linear","smooth","out"].includes(e?.easing):
            typeof e?.color==="string"&&/^#[0-9A-F]{6}$/.test(e.color)&&(id!=="light"||["point","directional"].includes(e.kind));
        return keys(e,["enabled"].concat(fields,Object.keys(bounds)))&&typeof e.enabled==="boolean"&&valueOk&&Object.keys(bounds).every(k=>Number.isInteger(e[k])&&e[k]>=bounds[k][0]&&e[k]<=bounds[k][1]);
    }))return false;
    return v.version===2||(!faceOverlap(v)&&validMotion(v.motion)&&(!v.motion||timelineExtent(v)<=v.motion.recipe.durationMs));
}
function edit(v,id,key,value){
    if(!valid(v)||!Object.prototype.hasOwnProperty.call(limits,id))return null;
    let next=v.version===2&&v[id]&&Object.prototype.hasOwnProperty.call(v[id],key)?clone(v):upgrade(v);
    if(!Object.prototype.hasOwnProperty.call(next[id],key))return null;
    next[id][key]=key==="color"&&typeof value==="string"?value.toUpperCase():value;
    if(!valid(next)&&next.version===2){next=upgrade(v);next[id][key]=key==="color"&&typeof value==="string"?value.toUpperCase():value;}
    return valid(next)?next:null;
}
function timelineExtent(v){
    if(v.version===2)return Math.max(v.flash.enabled?v.flash.durationMs:0,v.glitter.enabled?v.glitter.durationMs:0,v.sound.enabled?v.sound.atMs+100:0,v.wear.enabled?v.wear.startMs+2*v.wear.exposureSteps*v.wear.stepMs:0,300);
    return Math.max(300,v.glow.enabled&&v.glow.durationMs===0?v.glow.startMs+300:0,...Object.keys(limits).map(id=>windowFor(v,id)?.[1]??0));
}
function duration(v){return valid(v)?timelineExtent(v):300;}
function strength(t,ms){
    if(t<0||t>=ms)return 0;
    const p=t/ms;return p<.25?p/.25:Math.pow((1-p)/.75,2);
}
function inside(v,id,t){const w=windowFor(v,id);return !!w&&t>=w[0]&&t<w[1];}
function sample(v,t){
    if(!valid(v)||!Number.isFinite(t))return null;
    const r=upgrade(v);
    const glow=r.glow.enabled?(r.glow.durationMs===0?(t>=r.glow.startMs?1:0):strength(t-r.glow.startMs,r.glow.durationMs))*r.glow.opacity/1000:0;
    const out={glow:glow,
        flash:r.flash.enabled?strength(t-r.flash.startMs,r.flash.durationMs)*r.flash.opacity/1000:0,
        glitter:r.glitter.enabled?strength(t-r.glitter.startMs,r.glitter.durationMs)*r.glitter.opacity/1000:0};
    if(v.version===3)Object.assign(out,{light:inside(r,"light",t)?strength(t-r.light.startMs,r.light.durationMs):0,distortion:inside(r,"distortion",t),wear:inside(r,"wear",t)});
    return out;
}
function cueCrossed(v,previous,next){return valid(v)&&v.sound.enabled&&Number.isFinite(previous)&&Number.isFinite(next)&&next>previous&&previous<v.sound.atMs&&next>=v.sound.atMs;}
function wearStep(v,t){return valid(v)&&v.wear.enabled?Math.max(0,Math.min(60,Math.floor((t-v.wear.startMs)/v.wear.stepMs))):0;}
function manifest(){
    const r=upgrade(initial());
    r.glow={enabled:true,color:"#55CFCA",opacity:780,spread:14,startMs:0,durationMs:720};
    r.distortion={enabled:true,kind:"manifest",easing:"smooth",startMs:180,durationMs:850,strength:650,frequency:5,centerX:500,centerY:500};
    r.flash={enabled:true,color:"#DCF3FA",opacity:480,startMs:850,durationMs:400};
    r.glitter={enabled:true,color:"#F2BE4E",opacity:850,count:7,startMs:950,durationMs:650};
    r.sound={enabled:true,tone:"press",atMs:920};
    r.light={enabled:true,kind:"point",color:"#F2BE4E",startMs:1030,durationMs:500,azimuth:300,elevation:52,intensity:160,distance:100};
    r.wear={enabled:true,material:"plastic",startMs:1530,exposureSteps:1,stepMs:100};
    return valid(r)?r:null;
}
function ordered(v){if(Array.isArray(v))return v.map(ordered);if(v!==null&&typeof v==="object"){const out={};for(const k of Object.keys(v).sort())out[k]=ordered(v[k]);return out;}return v;}
function fingerprint(v){return JSON.stringify(ordered(v));}
function admitted(entry){
    const d=entry?.document,r=entry?.ref;
    return !!entry&&typeof entry.name==="string"&&entry.name.length>0&&keys(d,["kind","version","id","revision","recipe"])
        &&d.kind==="hologram-effects"&&d.version===1&&valid(d.recipe)&&keys(r,["domain","id","version","revision","sha256"])
        &&r.domain==="authoring-effects"&&r.version===1&&typeof r.id==="string"&&/^[a-z][a-z0-9-]{0,63}$/.test(r.id)&&r.id===d.id
        &&r.revision===d.revision&&Number.isInteger(r.revision)&&r.revision>0&&typeof r.sha256==="string"&&/^[0-9a-f]{64}$/.test(r.sha256);
}
if(typeof module!=="undefined")module.exports={initial,valid,edit,duration,sample,limits,layer,upgrade,manifest,faceOverlap,validMotion,cueCrossed,wearStep};

