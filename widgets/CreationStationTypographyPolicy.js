// Standalone reusable typography. Installed/default family references only;
// exact color values independent of the current palette, spectral halo mode
// retains the existing Prism implementation rather than serializing a shader.
const domain="authoring-typography";
const kind="hologram-typography";
function keys(o,fields){return !!o&&typeof o==="object"&&!Array.isArray(o)
    &&Object.keys(o).length===fields.length&&fields.every(k=>Object.prototype.hasOwnProperty.call(o,k));}
function family(v){return typeof v==="string"&&v.trim().length>0&&v.length<=128&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(v);}
function color(v){return typeof v==="string"&&/^#[0-9A-F]{6}$/.test(v);}
function integer(v,min,max){return Number.isInteger(v)&&v>=min&&v<=max;}
function normalize(doc,saved=false){
    if(!keys(doc,["version","id","revision","kind","font","ink","halo"])||doc.version!==1||doc.kind!==kind
            ||typeof doc.id!=="string"||!/^[a-z][a-z0-9-]{0,63}$/.test(doc.id)
            ||!integer(doc.revision,saved?1:0,Number.MAX_SAFE_INTEGER)||(!saved&&doc.revision!==0))return null;
    const f=doc.font,i=doc.ink,h=doc.halo;
    if(!keys(f,["kind","family","pixelSize","bold","italic"])||
        !((f.kind==="system-default"&&f.family==="")||(f.kind==="installed"&&family(f.family)))||
        !integer(f.pixelSize,8,48)||typeof f.bold!=="boolean"||typeof f.italic!=="boolean"||
        !keys(i,["plain","styled"])||!color(i.plain)||!color(i.styled)||
        !keys(h,["mode","color","strengthPercent"])||
        !((h.mode==="spectral"&&h.color===null)||(h.mode==="solid"&&color(h.color)))||
        !integer(h.strengthPercent,0,200))return null;
    return JSON.parse(JSON.stringify(doc));
}
function fingerprint(doc){
    return doc?JSON.stringify([doc.font.kind,doc.font.family,doc.font.pixelSize,doc.font.bold,doc.font.italic,
        doc.ink.plain,doc.ink.styled,doc.halo.mode,doc.halo.color,doc.halo.strengthPercent]):"";
}
if(typeof module!=="undefined")module.exports={domain,kind,normalize,fingerprint};
