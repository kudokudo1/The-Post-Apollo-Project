.pragma library

// Straight RGBA8 in the artwork's current RGB encoding (not linear light).
// W3C Compositing and Blending Level 1 §9.1 and §10.1, source-over,
// https://www.w3.org/TR/compositing-1/ . Additional channel modes are
// explicitly defined here; no claim of Clip Studio byte-for-byte parity.
var modes = Object.freeze([
    ["normal","Normal"],["darken","Darken"],["multiply","Multiply"],
    ["color-burn","Color Burn"],["linear-burn","Linear Burn"],["subtract","Subtract"],
    ["lighten","Lighten"],["screen","Screen"],["color-dodge","Color Dodge"],
    ["glow-dodge","Glow Dodge"],["add","Add"],["add-glow","Add Glow"],
    ["overlay","Overlay"],["soft-light","Soft Light"],["hard-light","Hard Light"],
    ["difference","Difference"],["vivid-light","Vivid Light"]
].map(row => Object.freeze({id:row[0],label:row[1]})));

// Pass Through is a folder-only compositing operation, never a pigment blend.
var folderModes = Object.freeze([Object.freeze({id:"pass-through",label:"Pass Through"})].concat(modes));
function validFolderMode(mode) { return mode==="pass-through"||validMode(mode); }

var maxPixels = 4194304; // tile larger canvases; never allocate the world size
function validMode(mode) { return modes.some(m => m.id === mode); }
function clamp(v) { return Math.max(0,Math.min(1,v)); }
function burn(b,s) { return b===1 ? 1 : s===0 ? 0 : 1-Math.min(1,(1-b)/s); }
function dodge(b,s) { return b===0 ? 0 : s===1 ? 1 : Math.min(1,b/(1-s)); }
function hard(b,s) { return s <= 0.5 ? 2*b*s : 1-2*(1-b)*(1-s); }
function soft(b,s) {
    if (s<=0.5) return b-(1-2*s)*b*(1-b);
    const d=b<=0.25 ? ((16*b-12)*b+4)*b : Math.sqrt(b);
    return b+(2*s-1)*(d-b);
}
function channel(b,s,mode) {
    switch(mode) {
    case "normal": return s;
    case "darken": return Math.min(b,s);
    case "multiply": return b*s;
    case "color-burn": return burn(b,s);
    case "linear-burn": return Math.max(0,b+s-1);
    case "subtract": return Math.max(0,b-s);
    case "lighten": return Math.max(b,s);
    case "screen": return 1-(1-b)*(1-s);
    case "color-dodge": return dodge(b,s);
    // Original Glow variants: clip the final weighted contribution, not
    // each overlapping color first. Finite 8-bit reciprocal at white.
    case "glow-dodge": return b/Math.max(1/255,1-s);
    case "add": return Math.min(1,b+s);
    case "add-glow": return b+s;
    case "overlay": return hard(s,b);
    case "soft-light": return soft(b,s);
    case "hard-light": return hard(b,s);
    case "difference": return Math.abs(b-s);
    case "vivid-light": return s<=0.5 ? burn(b,2*s) : dodge(b,2*s-1);
    }
    return 0; // caller validated exact mode, never a fallback dispatch
}
function weightValid(opacity) { return typeof opacity==="number" && Number.isFinite(opacity) && opacity>=0 && opacity<=1; }
function byte(v) { return Number.isInteger(v) && v>=0 && v<=255; }
function rangeValid(x,length) {
    if(!x || typeof x.length!=="number" || x.length!==length) return false;
    for(let i=0;i<length;i++) if(!byte(x[i])) return false;
    return true;
}
function pixelAt(dst,src,i,mode,opacity) {
    const ab=dst[i+3]/255, as=src[i+3]/255*opacity;
    if(as===0) return; // preserve untouched bytes; no ghost transparent pigment
    const ao=as+ab*(1-as);
    for(let c=0;c<3;c++){
        const b=dst[i+c]/255,s=src[i+c]/255;
        // Backdrop-only, source-only, overlap. Preserve source color over
        // transparent backdrop for EVERY mode, including darkening.
        const p=(1-as)*ab*b+as*(1-ab)*s+as*ab*channel(b,s,mode);
        dst[i+c]=Math.round(255*clamp(p/ao));
    }
    dst[i+3]=Math.round(255*ao);
}
function blendPixel(backdrop,source,mode,opacity=1) {
    if(!validMode(mode)||!weightValid(opacity)||!rangeValid(backdrop,4)||!rangeValid(source,4)) return null;
    const output=Array.from(backdrop);
    pixelAt(output,source,0,mode,opacity);
    return output;
}
// Compose one equal-sized tile in place. The caller supplies an isolated,
// already rasterized layer (opacity not baked in), never a live source layer.
// Validate entire tile before writing, reject unknown modes and aliasing.
function compose(backdrop,source,mode,opacity=1) {
    if(!validMode(mode)||!weightValid(opacity)||!backdrop||!source||backdrop===source
            ||!Number.isInteger(backdrop.length)||backdrop.length<4
            ||backdrop.length%4!==0||backdrop.length>maxPixels*4
            ||(backdrop.buffer&&source.buffer&&backdrop.buffer===source.buffer)
            ||!rangeValid(backdrop,backdrop.length)||!rangeValid(source,backdrop.length)) return false;
    for(let i=0;i<backdrop.length;i+=4) pixelAt(backdrop,source,i,mode,opacity);
    return true;
}

// Blend into the already isolated root silhouette. Source alpha changes color
// only inside existing base alpha; cannot add opacity beyond that silhouette.
// The base's opacity and external mode are applied once to the completed stack.
function clipCompose(backdrop,source,mode,opacity=1){
    if(!validMode(mode)||!weightValid(opacity)||!backdrop||!source||backdrop===source
        ||!Number.isInteger(backdrop.length)||backdrop.length<4||backdrop.length%4!==0||backdrop.length>maxPixels*4
        ||(backdrop.buffer&&source.buffer&&backdrop.buffer===source.buffer)
        ||!rangeValid(backdrop,backdrop.length)||!rangeValid(source,backdrop.length))return false;
    for(let i=0;i<backdrop.length;i+=4){if(!backdrop[i+3]||!source[i+3])continue;
        const a=source[i+3]/255*opacity;
        for(let c=0;c<3;c++){const b=backdrop[i+c]/255,s=source[i+c]/255;backdrop[i+c]=Math.round(255*clamp((1-a)*b+a*channel(b,s,mode)));}
    }return true;
}

// Native grayscale mask source is opaque; RGB channels agree. Multiply only
// artwork alpha; never modify the durable straight color or backing paper.
function applyMask(source,mask){
    if(!source||!mask||source===mask||source.length<4||source.length%4!==0||source.length>maxPixels*4||!rangeValid(source,source.length)||!rangeValid(mask,source.length))return false;
    for(let i=0;i<mask.length;i+=4)if(mask[i+3]!==255||mask[i]!==mask[i+1]||mask[i]!==mask[i+2])return false;
    for(let i=0;i<source.length;i+=4){source[i+3]=Math.round(source[i+3]*mask[i]/255);if(!source[i+3])source[i]=source[i+1]=source[i+2]=0;}
    return true;
}

// A pass-through group starts with an exact copy of the incoming backdrop.
// Its whole result is interpolated with the unchanged backdrop in premultiplied
// RGBA, not composed over that backdrop a second time. This preserves partial
// alpha and makes group opacity a weight on the whole net effect.
function mixBackdrop(backdrop,result,opacity=1,mask=null){
    if(!weightValid(opacity)||!backdrop||!result||backdrop===result||!Number.isInteger(backdrop.length)
        ||backdrop.length<4||backdrop.length%4||backdrop.length>maxPixels*4
        ||(backdrop.buffer&&result.buffer&&backdrop.buffer===result.buffer)
        ||!rangeValid(backdrop,backdrop.length)||!rangeValid(result,backdrop.length))return false;
    if(mask){if(mask===backdrop||mask===result||!rangeValid(mask,backdrop.length))return false;
        for(let i=0;i<mask.length;i+=4)if(mask[i+3]!==255||mask[i]!==mask[i+1]||mask[i]!==mask[i+2])return false;}
    for(let i=0;i<backdrop.length;i+=4){
        const t=opacity*(mask?mask[i]/255:1);if(!t)continue;
        if(t===1){for(let c=0;c<4;c++)backdrop[i+c]=result[i+c];continue;}
        const a=backdrop[i+3]*(1-t),b=result[i+3]*t,ao=a+b;
        if(ao===0){backdrop[i]=backdrop[i+1]=backdrop[i+2]=backdrop[i+3]=0;continue;}
        for(let c=0;c<3;c++)backdrop[i+c]=Math.round((a*backdrop[i+c]+b*result[i+c])/ao);
        backdrop[i+3]=Math.round(ao);
        if(!backdrop[i+3])backdrop[i]=backdrop[i+1]=backdrop[i+2]=0;
    }return true;
}
