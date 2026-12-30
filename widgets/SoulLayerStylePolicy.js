// Nondestructive document appearance. v1 Color Overlay remains readable;
// v2 adds an independently enabled outer Euclidean outline.
function defaults(){return {version:1,colorOverlay:{enabled:false,color:"#c74ec7",opacity:100}};}
function outlineDefaults(){return {enabled:false,color:"#ffffff",opacity:100,size:4};}
function exact(value,keys){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===keys.length&&keys.every(k=>Object.prototype.hasOwnProperty.call(value,k));}
function ink(o){return typeof o.enabled==="boolean"&&typeof o.color==="string"&&/^#[0-9a-fA-F]{6}$/.test(o.color)&&Number.isInteger(o.opacity)&&o.opacity>=0&&o.opacity<=100;}
function normalize(value){
    if(!value||![1,2].includes(value.version)||!exact(value,value.version===1?["version","colorOverlay"]:["version","colorOverlay","outline"]))return null;
    const o=value.colorOverlay;
    if(!exact(o,["enabled","color","opacity"])||!ink(o))return null;
    const n={version:value.version,colorOverlay:{enabled:o.enabled,color:o.color.toLowerCase(),opacity:o.opacity}};
    if(value.version===2){
        const s=value.outline;
        if(!exact(s,["enabled","color","opacity","size"])||!ink(s)||!Number.isInteger(s.size)||s.size<1||s.size>32)return null;
        n.outline={enabled:s.enabled,color:s.color.toLowerCase(),opacity:s.opacity,size:s.size};
    }
    return n;
}
function outlineActive(value){const n=normalize(value);return !!n?.outline?.enabled&&n.outline.opacity>0;}
function active(value){const n=normalize(value);return !!n&&(n.colorOverlay.enabled&&n.colorOverlay.opacity>0||!!n.outline?.enabled&&n.outline.opacity>0);}
function outlinePadding(value,scale){const n=normalize(value);return !!n?.outline?.enabled&&n.outline.opacity>0?Math.ceil(n.outline.size*scale)+1:0;}
function validLayer(layer){return !Object.prototype.hasOwnProperty.call(layer,"layerStyle")||!!normalize(layer.layerStyle);}
function paint(ctx,value,width,height,scale=1,Outline=null){
    const n=normalize(value);if(!n)return true;
    if(n.colorOverlay.enabled&&n.colorOverlay.opacity){
        // Source-atop preserves exact destination coverage; only RGB is mixed.
        ctx.save();ctx.globalCompositeOperation="source-atop";ctx.globalAlpha=n.colorOverlay.opacity/100;ctx.fillStyle=n.colorOverlay.color;
        ctx.fillRect(0,0,width,height);ctx.restore();
    }
    if(!n.outline?.enabled||!n.outline.opacity)return true;
    const w=Math.floor(width),h=Math.floor(height);
    if(!Outline||w<1||h<1||w*h>Outline.MAX_PIXELS)return false;
    const rgba=ctx.getImageData(0,0,w,h).data,mask=Outline.outline(rgba,w,h,n.outline.size*scale);
    if(!mask)return false;
    ctx.save();ctx.globalCompositeOperation="destination-over";ctx.fillStyle=n.outline.color;
    for(let y=0;y<h;y++){
        let x=0;while(x<w){const a=mask[y*w+x];if(!a){x++;continue;}const start=x++;while(x<w&&mask[y*w+x]===a)x++;ctx.globalAlpha=a*n.outline.opacity/25500;ctx.fillRect(start,y,x-start,1);}
    }
    ctx.restore();return true;
}
if(typeof module!=="undefined")module.exports={defaults,outlineDefaults,normalize,outlineActive,outlinePadding,active,validLayer,paint};
