// Nondestructive document appearance, not authored pixels or an FX clock.
// First version intentionally admits Color Overlay only. Spatial filters need
// expanded tile neighborhoods before they can be consistent at every seam.
function defaults(){return {version:1,colorOverlay:{enabled:false,color:"#c74ec7",opacity:100}};}
function exact(value,keys){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===keys.length&&keys.every(k=>Object.prototype.hasOwnProperty.call(value,k));}
function normalize(value){
    if(!exact(value,["version","colorOverlay"])||value.version!==1)return null;
    const o=value.colorOverlay;
    if(!exact(o,["enabled","color","opacity"])||typeof o.enabled!=="boolean"||typeof o.color!=="string"||!/^#[0-9a-fA-F]{6}$/.test(o.color)||!Number.isInteger(o.opacity)||o.opacity<0||o.opacity>100)return null;
    return {version:1,colorOverlay:{enabled:o.enabled,color:o.color.toLowerCase(),opacity:o.opacity}};
}
function active(value){const n=normalize(value);return !!n?.colorOverlay.enabled&&n.colorOverlay.opacity>0;}
function validLayer(layer){return !Object.prototype.hasOwnProperty.call(layer,"layerStyle")||!!normalize(layer.layerStyle);}
function paint(ctx,value,width,height){
    const n=normalize(value);if(!n?.colorOverlay.enabled||!n.colorOverlay.opacity)return;
    // Source-atop preserves exact destination coverage; only RGB is mixed.
    ctx.save();ctx.globalCompositeOperation="source-atop";ctx.globalAlpha=n.colorOverlay.opacity/100;ctx.fillStyle=n.colorOverlay.color;
    ctx.fillRect(0,0,width,height);ctx.restore();
}
if(typeof module!=="undefined")module.exports={defaults,normalize,active,validLayer,paint};
