// Nondestructive document appearance. v1 Color Overlay remains readable;
// v2 adds an independently enabled outer Euclidean outline; v3 adds
// independent finite-support Drop Shadow and Outer Glow.
function defaults(){return {version:1,colorOverlay:{enabled:false,color:"#c74ec7",opacity:100}};}
function outlineDefaults(){return {enabled:false,color:"#ffffff",opacity:100,size:4};}
function shadowDefaults(){return {enabled:false,color:"#000000",opacity:65,size:8,offsetX:4,offsetY:4};}
function glowDefaults(){return {enabled:false,color:"#c74ec7",opacity:100,size:8};}
function exact(value,keys){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===keys.length&&keys.every(k=>Object.prototype.hasOwnProperty.call(value,k));}
function ink(o){return typeof o.enabled==="boolean"&&typeof o.color==="string"&&/^#[0-9a-fA-F]{6}$/.test(o.color)&&Number.isInteger(o.opacity)&&o.opacity>=0&&o.opacity<=100;}
function normalize(value){
    if(!value||![1,2,3].includes(value.version)||!exact(value,value.version===1?["version","colorOverlay"]:value.version===2?["version","colorOverlay","outline"]:["version","colorOverlay","outline","dropShadow","outerGlow"]))return null;
    const o=value.colorOverlay;
    if(!exact(o,["enabled","color","opacity"])||!ink(o))return null;
    const n={version:value.version,colorOverlay:{enabled:o.enabled,color:o.color.toLowerCase(),opacity:o.opacity}};
    if(value.version>=2){
        const s=value.outline;
        if(!exact(s,["enabled","color","opacity","size"])||!ink(s)||!Number.isInteger(s.size)||s.size<1||s.size>32)return null;
        n.outline={enabled:s.enabled,color:s.color.toLowerCase(),opacity:s.opacity,size:s.size};
    }
    if(value.version===3){
        const d=value.dropShadow,g=value.outerGlow;
        if(!exact(d,["enabled","color","opacity","size","offsetX","offsetY"])||!ink(d)||!Number.isInteger(d.size)||d.size<1||d.size>32||!Number.isInteger(d.offsetX)||Math.abs(d.offsetX)>32||!Number.isInteger(d.offsetY)||Math.abs(d.offsetY)>32)return null;
        if(!exact(g,["enabled","color","opacity","size"])||!ink(g)||!Number.isInteger(g.size)||g.size<1||g.size>32)return null;
        n.dropShadow={enabled:d.enabled,color:d.color.toLowerCase(),opacity:d.opacity,size:d.size,offsetX:d.offsetX,offsetY:d.offsetY};
        n.outerGlow={enabled:g.enabled,color:g.color.toLowerCase(),opacity:g.opacity,size:g.size};
    }
    return n;
}
function enabled(v){return !!v?.enabled&&v.opacity>0;}
function spatialActive(value){const n=normalize(value);return !!n&&(enabled(n.outline)||enabled(n.outerGlow)||enabled(n.dropShadow));}
function active(value){const n=normalize(value);return !!n&&(enabled(n.colorOverlay)||enabled(n.outline)||enabled(n.outerGlow)||enabled(n.dropShadow));}
function spatialPadding(value,scale){
    const n=normalize(value);if(!n)return 0;let support=0;
    if(enabled(n.outline))support=Math.max(support,Math.ceil(n.outline.size*scale)+1);
    if(enabled(n.outerGlow))support=Math.max(support,Math.ceil(n.outerGlow.size*scale)+1);
    if(enabled(n.dropShadow))support=Math.max(support,Math.ceil(n.dropShadow.size*scale)+Math.max(Math.abs(Math.round(n.dropShadow.offsetX*scale)),Math.abs(Math.round(n.dropShadow.offsetY*scale)))+1);
    return support;
}
function validLayer(layer){return !Object.prototype.hasOwnProperty.call(layer,"layerStyle")||!!normalize(layer.layerStyle);}
function paint(ctx,value,width,height,scale=1,Outline=null){
    const n=normalize(value);if(!n)return true;
    if(n.colorOverlay.enabled&&n.colorOverlay.opacity){
        // Source-atop preserves exact destination coverage; only RGB is mixed.
        ctx.save();ctx.globalCompositeOperation="source-atop";ctx.globalAlpha=n.colorOverlay.opacity/100;ctx.fillStyle=n.colorOverlay.color;
        ctx.fillRect(0,0,width,height);ctx.restore();
    }
    if(!enabled(n.outline)&&!enabled(n.outerGlow)&&!enabled(n.dropShadow))return true;
    const w=Math.floor(width),h=Math.floor(height);
    if(!Outline||w<1||h<1||w*h>Outline.MAX_PIXELS)return false;
    // One immutable source-alpha sample. Neither glow nor shadow can grow
    // outward from another synthetic effect or feed a subsequent effect.
    const rgba=ctx.getImageData(0,0,w,h).data;
    function behind(mask,effect){
        if(!mask)return false;
        ctx.save();ctx.globalCompositeOperation="destination-over";ctx.fillStyle=effect.color;
        for(let y=0;y<h;y++){
            let x=0;while(x<w){const a=mask[y*w+x];if(!a){x++;continue;}const start=x++;while(x<w&&mask[y*w+x]===a)x++;ctx.globalAlpha=a*effect.opacity/25500;ctx.fillRect(start,y,x-start,1);}
        }
        ctx.restore();return true;
    }
    if(enabled(n.outline)&&!behind(Outline.outline(rgba,w,h,n.outline.size*scale),n.outline))return false;
    if(enabled(n.outerGlow)&&!behind(Outline.shadow(rgba,w,h,n.outerGlow.size*scale,0,0,true),n.outerGlow))return false;
    if(enabled(n.dropShadow)&&!behind(Outline.shadow(rgba,w,h,n.dropShadow.size*scale,Math.round(n.dropShadow.offsetX*scale),Math.round(n.dropShadow.offsetY*scale)),n.dropShadow))return false;
    return true;
}
if(typeof module!=="undefined")module.exports={defaults,outlineDefaults,shadowDefaults,glowDefaults,normalize,spatialActive,spatialPadding,active,validLayer,paint};
