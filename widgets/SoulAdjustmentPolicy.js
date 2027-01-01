// v1 is a pixel-local, straight-RGBA adjustment of the existing group
// accumulator. Alpha is invariant; opacity mixes original and transformed RGB.
function defaults(){return {version:1,brightness:0,contrast:0,hue:0,saturation:0};}
function valid(v){return !!v&&Object.keys(v).length===5&&v.version===1&&["brightness","contrast","saturation"].every(k=>Number.isInteger(v[k])&&Math.abs(v[k])<=100)&&Number.isInteger(v.hue)&&Math.abs(v.hue)<=180;}
function isLayer(l){return l?.storageType==="adjustment";}
function validLayer(l){if(!isLayer(l))return !("adjustment" in l);return valid(l.adjustment)&&Array.isArray(l.content)&&!l.content.length&&(l.blendMode??"normal")==="normal"&&(!("clipBaseId" in l)||typeof l.clipBaseId==="string"&&/^layer-[1-9][0-9]{0,8}$/.test(l.clipBaseId))&&!["protectAlpha","layerStyle","linkGroupId","coverageTint"].some(k=>k in l);}
function clamp(x){return Math.max(0,Math.min(1,x));}
function apply(rgba,v,opacity,mask=null){
    if(!valid(v)||!Number.isFinite(opacity)||opacity<0||opacity>1||!rgba||rgba.length%4||rgba.length>4194304*4)return false;
    if(mask){if(mask===rgba||mask.length!==rgba.length)return false;for(let i=0;i<mask.length;i+=4)if(mask[i+3]!==255||mask[i]!==mask[i+1]||mask[i]!==mask[i+2])return false;}
    if(!opacity||!v.brightness&&!v.contrast&&!v.hue&&!v.saturation)return true;
    const b=v.brightness/100,c=(v.contrast+100)/100,s=v.saturation/100,turn=v.hue/60;
    for(let i=0;i<rgba.length;i+=4){
        const amount=opacity*(mask?mask[i]/255:1);if(!rgba[i+3]||!amount)continue;
        const r0=rgba[i],g0=rgba[i+1],b0=rgba[i+2];
        let r=clamp((r0/255-.5)*c+.5+b),g=clamp((g0/255-.5)*c+.5+b),blue=clamp((b0/255-.5)*c+.5+b);
        if(s||turn){
            const hi=Math.max(r,g,blue),lo=Math.min(r,g,blue),delta=hi-lo;
            let h=0,sat=hi?delta/hi:0;
            if(delta)h=hi===r?(g-blue)/delta:hi===g?(blue-r)/delta+2:(r-g)/delta+4;
            h=((h+turn)%6+6)%6;
            // Relative saturation: positive expands existing chroma; grayscale
            // remains grayscale rather than inventing an undefined hue.
            sat=clamp(sat*(1+s));
            const chroma=hi*sat,x=chroma*(1-Math.abs(h%2-1)),m=hi-chroma;
            const sector=Math.floor(h);
            r=m+(sector===0||sector===5?chroma:sector===1||sector===4?x:0);
            g=m+(sector===1||sector===2?chroma:sector===0||sector===3?x:0);
            blue=m+(sector===3||sector===4?chroma:sector===2||sector===5?x:0);
        }
        rgba[i]=Math.round(r0*(1-amount)+r*255*amount);rgba[i+1]=Math.round(g0*(1-amount)+g*255*amount);rgba[i+2]=Math.round(b0*(1-amount)+blue*255*amount);
    }
    return true;
}

if(typeof module!=="undefined")module.exports={defaults,valid,isLayer,validLayer,apply};
