// Local bounded effect composition. Preview only, no runtime target.
const defaults={version:1,glow:{enabled:true,color:"#00FFFF",opacity:550,spread:10},
    flash:{enabled:false,color:"#FFD94A",opacity:400,durationMs:450},
    glitter:{enabled:false,color:"#FF00FF",opacity:700,count:5,durationMs:650}};
const limits={glow:{opacity:[0,1000],spread:[1,20]},
    flash:{opacity:[0,700],durationMs:[300,1500]},glitter:{opacity:[0,1000],count:[1,10],durationMs:[300,1800]}};
function clone(v){return JSON.parse(JSON.stringify(v));}
function initial(){return clone(defaults);}
function keys(v,k){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).length===k.length&&k.every(x=>Object.prototype.hasOwnProperty.call(v,x));}
function valid(v){
    if(!keys(v,["version","glow","flash","glitter"])||v.version!==1)return false;
    return Object.keys(limits).every(id=>{
        const e=v[id],spec=limits[id];
        return keys(e,["enabled","color"].concat(Object.keys(spec)))&&typeof e.enabled==="boolean"
            &&typeof e.color==="string"&&/^#[0-9A-F]{6}$/.test(e.color)&&Object.keys(spec).every(k=>Number.isInteger(e[k])&&e[k]>=spec[k][0]&&e[k]<=spec[k][1]);
    });
}
function edit(v,id,key,value){
    if(!valid(v)||!Object.prototype.hasOwnProperty.call(limits,id)||!Object.prototype.hasOwnProperty.call(v[id],key))return null;
    const next=clone(v);next[id][key]=key==="color"&&typeof value==="string"?value.toUpperCase():value;return valid(next)?next:null;
}
function duration(v){return valid(v)?Math.max(v.flash.enabled?v.flash.durationMs:0,v.glitter.enabled?v.glitter.durationMs:0,300):300;}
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
