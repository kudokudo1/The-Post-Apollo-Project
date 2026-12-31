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
// Fill is source pigment coverage, independent of final layer opacity.
// A missing field means 100 for every legacy record.
function fillSupported(layer){return !!layer&&!["adjustment","perspective3d","ruler-frame"].includes(layer.storageType)&&!layer.content?.some(m=>!!m.cmyk);}
function validFill(layer){return !Object.prototype.hasOwnProperty.call(layer,"fill")||fillSupported(layer)&&Number.isInteger(layer.fill)&&layer.fill>=0&&layer.fill<=100;}
function validLayer(layer){return validFill(layer)&&(!Object.prototype.hasOwnProperty.call(layer,"layerStyle")||!!normalize(layer.layerStyle));}
function attenuate(ctx,width,height,fill){
    if(fill===100)return;
    if(fill===0){ctx.clearRect(0,0,width,height);return;}
    ctx.save();ctx.globalCompositeOperation="destination-in";ctx.globalAlpha=fill/100;ctx.fillStyle="#ffffff";ctx.fillRect(0,0,width,height);ctx.restore();
}
// Color Overlay is an independent layer effect, not ordinary source pigment.
// Compose against the original alpha: F=0 still shows the selected overlay
// coverage, and F=100 is exactly the legacy source-atop appearance.
function overlayFill(image,overlay,fill){
    const f=fill/100,o=overlay.opacity/100,weight=o+(1-o)*f;
    const c=[parseInt(overlay.color.slice(1,3),16),parseInt(overlay.color.slice(3,5),16),parseInt(overlay.color.slice(5,7),16)];
    for(let i=0;i<image.length;i+=4){
        const a=image[i+3];if(!a||!weight){image[i]=image[i+1]=image[i+2]=image[i+3]=0;continue;}
        for(let j=0;j<3;j++)image[i+j]=Math.round((image[i+j]*f*(1-o)+c[j]*o)/weight);
        image[i+3]=Math.round(a*weight);
    }
    return image;
}
function paint(ctx,value,width,height,scale=1,Outline=null,fill=100){
    if(!Number.isInteger(fill)||fill<0||fill>100)return false;
    const n=normalize(value),spatial=spatialActive(n),overlay=enabled(n?.colorOverlay);
    if(!n){attenuate(ctx,width,height,fill);return true;}
    const w=Math.floor(width),h=Math.floor(height);
    if((spatial||overlay&&fill<100)&&(!Outline||w<1||h<1||w*h>Outline.MAX_PIXELS))return false;
    // Preserve immutable original source-alpha for every spatial effect.
    // At default 100 preserve the established source-atop fast path exactly.
    let rgba=spatial&&fill<100?ctx.getImageData(0,0,w,h).data:null;
    if(overlay&&fill===100){
        ctx.save();ctx.globalCompositeOperation="source-atop";ctx.globalAlpha=n.colorOverlay.opacity/100;ctx.fillStyle=n.colorOverlay.color;
        ctx.fillRect(0,0,width,height);ctx.restore();
    }else if(overlay){
        const pixels=Array.from(ctx.getImageData(0,0,w,h).data);overlayFill(pixels,n.colorOverlay,fill);
        ctx.save();ctx.globalCompositeOperation="source-over";ctx.globalAlpha=1;ctx.clearRect(0,0,w,h);
        for(let y=0;y<h;y++)for(let x=0;x<w;){const i=(y*w+x)*4,a=pixels[i+3];if(!a){x++;continue;}
            const start=x++;while(x<w){const j=(y*w+x)*4;if(pixels[j]!==pixels[i]||pixels[j+1]!==pixels[i+1]||pixels[j+2]!==pixels[i+2]||pixels[j+3]!==a)break;x++;}
            ctx.globalAlpha=a/255;ctx.fillStyle="rgb("+pixels[i]+","+pixels[i+1]+","+pixels[i+2]+")";ctx.fillRect(start,y,x-start,1);}
        ctx.restore();
    }else attenuate(ctx,width,height,fill);
    if(!spatial)return true;
    if(!rgba)rgba=ctx.getImageData(0,0,w,h).data;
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
if(typeof module!=="undefined")module.exports={defaults,outlineDefaults,shadowDefaults,glowDefaults,normalize,spatialActive,spatialPadding,active,fillSupported,validFill,validLayer,overlayFill,paint};
