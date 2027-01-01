// Last successful New Canvas form only. No documents, names, paths, content,
// credentials or active workspace state.
var VERSION=1, MAX_TEXT=4096
// Append-only IDs: legacy persisted IDs 0–4 retain their exact meaning.
// Sizes are either physical inches (resolved at selected DPI) or fixed pixels.
var presets=[
 {id:0,short:"Custom",label:"Custom",unit:"custom",width:0,height:0},
 {id:1,short:"A4",label:"A4 · 210×297 mm",unit:"in",width:210/25.4,height:297/25.4},
 {id:2,short:"US Letter",label:"US Letter · 8.5×11 in",unit:"in",width:8.5,height:11},
 {id:3,short:"JIS B4",label:"JIS B4 · 257×364 mm",unit:"in",width:257/25.4,height:364/25.4},
 {id:4,short:"Tabloid",label:"Tabloid · 11×17 in",unit:"in",width:11,height:17},
 {id:5,short:"SVGA",label:"SVGA · 800×600 px",unit:"px",width:800,height:600},
 {id:6,short:"XGA",label:"XGA · 1024×768 px",unit:"px",width:1024,height:768},
 {id:7,short:"WXGA",label:"WXGA · 1280×800 px",unit:"px",width:1280,height:800},
 {id:8,short:"SXGA",label:"SXGA · 1280×1024 px",unit:"px",width:1280,height:1024},
 {id:9,short:"WSXGA",label:"WSXGA · 1600×1024 px",unit:"px",width:1600,height:1024},
 {id:10,short:"UXGA",label:"UXGA · 1600×1200 px",unit:"px",width:1600,height:1200},
 {id:11,short:"FHD",label:"FHD · 1920×1080 px",unit:"px",width:1920,height:1080},
 {id:12,short:"WUXGA",label:"WUXGA · 1920×1200 px",unit:"px",width:1920,height:1200},
 {id:13,short:"4K UHD",label:"4K UHD · 3840×2160 px",unit:"px",width:3840,height:2160},
 {id:14,short:"Postcard",label:"Postcard · 100×148 mm",unit:"in",width:100/25.4,height:148/25.4},
 {id:15,short:"Sticker",label:"Sticker · 370×320 px",unit:"px",width:370,height:320},
 {id:16,short:"Anim Sticker 1",label:"Animate Sticker 1 · 320×370 px",unit:"px",width:320,height:370},
 {id:17,short:"Anim Sticker ×2",label:"Animate Sticker ×2 · 640×540 px",unit:"px",width:640,height:540}
]
function presetDimensions(id,dpi){
    if(!int(id,1,presets.length-1)||!int(dpi,1,2400))return null
    const p=presets[id],scale=p.unit==="in"?dpi:1
    const width=Math.round(p.width*scale),height=Math.round(p.height*scale)
    return int(width,8,1000000)&&int(height,8,1000000)?{width,height}:null
}
var fields=["version","width","height","dpi","unit","colorExpression","project","paperPreset","paperEnabled","paperColor","guideOpacity","guide"]
var historyFields=fields.concat(["paperHistory"])
var animationFields=fields.concat(["animationSettings"])
var fullFields=historyFields.concat(["animationSettings"])
function exact(value,names){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===names.length&&names.every(k=>Object.prototype.hasOwnProperty.call(value,k))}
function int(v,min,max){return Number.isInteger(v)&&v>=min&&v<=max}
function defaults(){return {version:VERSION,width:120,height:120,dpi:96,unit:"px",colorExpression:"RGB",project:1,paperPreset:0,paperEnabled:false,paperColor:"#ffffff",guideOpacity:40,guide:null,paperHistory:[],animationSettings:{enabled:false,count:24}}}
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
    if(!(exact(value,fields)||exact(value,historyFields)||exact(value,animationFields)||exact(value,fullFields))||value.version!==VERSION||
        !int(value.width,8,1000000)||!int(value.height,8,1000000)||!int(value.dpi,1,2400)||
        !["px","in","cm"].includes(value.unit)||!["RGB","CMYK","Grayscale"].includes(value.colorExpression)||
        !int(value.project,1,6)||!int(value.paperPreset,0,presets.length-1)||typeof value.paperEnabled!=="boolean"||
        typeof value.paperColor!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value.paperColor)||!int(value.guideOpacity,0,100)||
        !guideShape(value.guide)||(value.guide!==null&&value.guide.observer!=="cpu"&&(typeof validGuide!=="function"||!validGuide(value.guide))))return null
    const animation=Object.prototype.hasOwnProperty.call(value,"animationSettings")?value.animationSettings:{enabled:false,count:24};
    if(!exact(animation,["enabled","count"])||typeof animation.enabled!=="boolean"||!int(animation.count,1,64)||animation.enabled&&value.colorExpression==="CMYK")return null
    const history=Object.prototype.hasOwnProperty.call(value,"paperHistory")?value.paperHistory:[]
    if(!Array.isArray(history)||history.length>7||history.some(c=>typeof c!=="string"||!/^#[0-9a-fA-F]{6}$/.test(c))||new Set(history.map(c=>c.toLowerCase())).size!==history.length)return null
    // A known preset receipt must correspond to its actual dimensions and DPI;
    // custom edits retain paperPreset 0 instead of claiming another paper.
    const size=presetDimensions(value.paperPreset,value.dpi)
    if(value.paperPreset&&(!size||size.width!==value.width||size.height!==value.height))return null
    var result={}
    for(var key of fields)result[key]=value[key]
    result.paperColor=value.paperColor.toLowerCase()
    result.paperHistory=history.map(c=>c.toLowerCase())
    result.animationSettings={enabled:animation.enabled,count:animation.count}
    result.guide=value.guide===null?null:JSON.parse(JSON.stringify(value.guide))
    return result
}
function encode(value,validGuide){const normalized=normalize(value,validGuide);if(!normalized)return null;const text=JSON.stringify(normalized)+"\n";return text.length<=MAX_TEXT?text:null}
function decode(text,validGuide){if(typeof text!=="string"||text.length>MAX_TEXT||!text.trim())return null;try{return normalize(JSON.parse(text),validGuide)}catch(e){return null}}
if(typeof module!=="undefined")module.exports={defaults,normalize,encode,decode,MAX_TEXT,presets,presetDimensions}
