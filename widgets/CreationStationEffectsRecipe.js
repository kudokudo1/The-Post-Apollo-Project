// Local bounded effect composition. Preview only, no runtime target.
const defaults={version:2,glow:{enabled:true,color:"#00FFFF",opacity:550,spread:10},
    flash:{enabled:false,color:"#FFD94A",opacity:400,durationMs:450},
    glitter:{enabled:false,color:"#FF00FF",opacity:700,count:5,durationMs:650},
    sound:{enabled:false,tone:"hover",atMs:150},wear:{enabled:false,material:"plastic",startMs:0,exposureSteps:3,stepMs:180}};
const limits={glow:{opacity:[0,1000],spread:[1,20]},
    flash:{opacity:[0,700],durationMs:[300,1500]},glitter:{opacity:[0,1000],count:[1,10],durationMs:[300,1800]},sound:{atMs:[0,1500]},wear:{startMs:[0,1500],exposureSteps:[1,12],stepMs:[80,500]}};
function clone(v){return JSON.parse(JSON.stringify(v));}
function initial(){return clone(defaults);}
function keys(v,k){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).length===k.length&&k.every(x=>Object.prototype.hasOwnProperty.call(v,x));}
function valid(v){
    if(!keys(v,["version","glow","flash","glitter","sound","wear"])||v.version!==2)return false;
    return Object.keys(limits).every(id=>{
        const e=v[id],spec=limits[id];
        const kind=id==="sound"?"tone":id==="wear"?"material":"color";
        const valueOk=id==="sound"?["hover","press"].includes(e?.tone):id==="wear"?["plastic","fur"].includes(e?.material):typeof e?.color==="string"&&/^#[0-9A-F]{6}$/.test(e.color);
        return keys(e,["enabled",kind].concat(Object.keys(spec)))&&typeof e.enabled==="boolean"&&valueOk&&Object.keys(spec).every(k=>Number.isInteger(e[k])&&e[k]>=spec[k][0]&&e[k]<=spec[k][1]);
    });
}
function edit(v,id,key,value){
    if(!valid(v)||!Object.prototype.hasOwnProperty.call(limits,id)||!Object.prototype.hasOwnProperty.call(v[id],key))return null;
    const next=clone(v);next[id][key]=key==="color"&&typeof value==="string"?value.toUpperCase():value;return valid(next)?next:null;
}
function duration(v){return valid(v)?Math.max(v.flash.enabled?v.flash.durationMs:0,v.glitter.enabled?v.glitter.durationMs:0,v.sound.enabled?v.sound.atMs+100:0,v.wear.enabled?v.wear.startMs+2*v.wear.exposureSteps*v.wear.stepMs:0,300):300;}
function strength(t,ms){
    // One soft, nonperiodic pulse. No repetitive or full-screen flash.
    if(t<0||t>=ms)return 0;
    const p=t/ms;return p<.25?p/.25:Math.pow((1-p)/.75,2);
}
function sample(v,t){
    if(!valid(v)||!Number.isFinite(t))return null;
    return {glow:v.glow.enabled?v.glow.opacity/1000:0,
        flash:v.flash.enabled?strength(t,v.flash.durationMs)*v.flash.opacity/1000:0,
        glitter:v.glitter.enabled?strength(t,v.glitter.durationMs)*v.glitter.opacity/1000:0};
}
if(typeof module!=="undefined")module.exports={initial,valid,edit,duration,sample,limits};

function cueCrossed(v,previous,next){return valid(v)&&v.sound.enabled&&Number.isFinite(previous)&&Number.isFinite(next)&&next>previous&&previous<v.sound.atMs&&next>=v.sound.atMs;}
function wearStep(v,t){return valid(v)&&v.wear.enabled?Math.max(0,Math.min(60,Math.floor((t-v.wear.startMs)/v.wear.stepMs))):0;}
if(typeof module!=="undefined"){module.exports.cueCrossed=cueCrossed;module.exports.wearStep=wearStep;}

function ordered(v){if(Array.isArray(v))return v.map(ordered);if(v!==null&&typeof v==="object"){const out={};for(const k of Object.keys(v).sort())out[k]=ordered(v[k]);return out;}return v;}
function fingerprint(v){return JSON.stringify(ordered(v));}
function admitted(entry){
    const d=entry?.document,r=entry?.ref;
    return !!entry&&typeof entry.name==="string"&&entry.name.length>0&&keys(d,["kind","version","id","revision","recipe"])
        &&d.kind==="hologram-effects"&&d.version===1&&valid(d.recipe)&&keys(r,["domain","id","version","revision","sha256"])
        &&r.domain==="authoring-effects"&&r.version===1&&typeof r.id==="string"&&/^[a-z][a-z0-9-]{0,63}$/.test(r.id)&&r.id===d.id
        &&r.revision===d.revision&&Number.isInteger(r.revision)&&r.revision>0&&typeof r.sha256==="string"&&/^[0-9a-f]{64}$/.test(r.sha256);
}
