// Last successful New Canvas form only. No documents, names, paths, content,
// credentials or active workspace state.
var VERSION=1, MAX_TEXT=4096
var fields=["version","width","height","dpi","unit","colorExpression","project","paperPreset","paperEnabled","paperColor","guideOpacity","guide"]
function exact(value,names){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===names.length&&names.every(k=>Object.prototype.hasOwnProperty.call(value,k))}
function int(v,min,max){return Number.isInteger(v)&&v>=min&&v<=max}
function defaults(){return {version:VERSION,width:120,height:120,dpi:96,unit:"px",colorExpression:"RGB",project:1,paperPreset:0,paperEnabled:false,paperColor:"#ffffff",guideOpacity:40,guide:null}}
function validUtc(value){if(typeof value!=="string"||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/.test(value))return false;const d=new Date(value+"Z");return Number.isFinite(d.getTime())&&d.toISOString().slice(0,19)===value;}
function guideShape(value){
    if(value===null)return true
    if(value?.mode==="checker")return exact(value,["mode"])
    if(value?.observer==="cpu")return value.mode==="live"?exact(value,["mode","observer"]):value.mode==="fixed"&&exact(value,["mode","observer","utc"])&&validUtc(value.utc)
    if(!["fixed","live"].includes(value?.mode))return false
    const manual=exact(value,["mode","lat","lon","utc"])||(value.observer==="manual"&&exact(value,["mode","observer","lat","lon","utc"]))
    return manual&&Number.isFinite(value.lat)&&Math.abs(value.lat)<=90&&Number.isFinite(value.lon)&&Math.abs(value.lon)<=180&&validUtc(value.utc)
}
function normalize(value,validGuide){
    if(!exact(value,fields)||value.version!==VERSION||
        !int(value.width,8,1000000)||!int(value.height,8,1000000)||!int(value.dpi,1,2400)||
        !["px","in","cm"].includes(value.unit)||!["RGB","CMYK","Grayscale"].includes(value.colorExpression)||
        !int(value.project,1,6)||!int(value.paperPreset,0,4)||typeof value.paperEnabled!=="boolean"||
        typeof value.paperColor!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value.paperColor)||!int(value.guideOpacity,0,100)||
        !guideShape(value.guide)||(value.guide!==null&&value.guide.observer!=="cpu"&&(typeof validGuide!=="function"||!validGuide(value.guide))))return null
    // A known preset receipt must correspond to its actual dimensions and DPI;
    // custom edits retain paperPreset 0 instead of claiming another paper.
    const inches=[[0,0],[210/25.4,297/25.4],[8.5,11],[257/25.4,364/25.4],[11,17]]
    if(value.paperPreset&&(Math.round(inches[value.paperPreset][0]*value.dpi)!==value.width||Math.round(inches[value.paperPreset][1]*value.dpi)!==value.height))return null
    var result={}
    for(var key of fields)result[key]=value[key]
    result.paperColor=value.paperColor.toLowerCase()
    result.guide=value.guide===null?null:JSON.parse(JSON.stringify(value.guide))
    return result
}
function encode(value,validGuide){const normalized=normalize(value,validGuide);if(!normalized)return null;const text=JSON.stringify(normalized)+"\n";return text.length<=MAX_TEXT?text:null}
function decode(text,validGuide){if(typeof text!=="string"||text.length>MAX_TEXT||!text.trim())return null;try{return normalize(JSON.parse(text),validGuide)}catch(e){return null}}
if(typeof module!=="undefined")module.exports={defaults,normalize,encode,decode,MAX_TEXT}
