// v1 is a pixel-local, straight-RGBA adjustment of the existing group
// accumulator. Alpha is invariant; opacity mixes original and transformed RGB.
function defaults(){return {version:1,brightness:0,contrast:0,hue:0,saturation:0};}
// Advanced typed corrections share the same accumulator, mask and history.
// Curve x coordinates are fixed 0,64,128,192,255; independent y values
// define an exact piecewise-linear RGB master transfer, not a spline.
function kinds(){return ["basic","levels","curves","black-white"];}
function kind(v){return v?.version===1?"basic":v?.kind??"basic";}
function defaultsFor(k){
    if(k==="levels")return {version:2,kind:k,inputBlack:0,inputWhite:255,gamma:100,outputBlack:0,outputWhite:255};
    if(k==="curves")return {version:2,kind:k,points:[0,64,128,192,255]};
    if(k==="black-white")return {version:2,kind:k,red:21,green:72,blue:7};
    return defaults();
}
function int(v,a,b){return Number.isInteger(v)&&v>=a&&v<=b;}
function exact(v,keys){return Object.keys(v).length===keys.length&&keys.every(k=>Object.prototype.hasOwnProperty.call(v,k));}
function valid(v){
    if(!v||typeof v!=="object"||Array.isArray(v))return false;
    if(v.version===1)return exact(v,["version","brightness","contrast","hue","saturation"])&&["brightness","contrast","saturation"].every(k=>int(v[k],-100,100))&&int(v.hue,-180,180);
    if(v.version!==2)return false;
    if(v.kind==="levels")return exact(v,["version","kind","inputBlack","inputWhite","gamma","outputBlack","outputWhite"])&&["inputBlack","inputWhite","outputBlack","outputWhite"].every(k=>int(v[k],0,255))&&v.inputBlack<v.inputWhite&&v.outputBlack<=v.outputWhite&&int(v.gamma,10,300);
    if(v.kind==="curves")return exact(v,["version","kind","points"])&&Array.isArray(v.points)&&v.points.length===5&&v.points.every(x=>int(x,0,255));
    if(v.kind==="black-white")return exact(v,["version","kind","red","green","blue"])&&["red","green","blue"].every(k=>int(v[k],0,200))&&v.red+v.green+v.blue>0;
    return false;
}
function curve(points,x){
    const xs=[0,64,128,192,255],i=x<=64?0:x<=128?1:x<=192?2:3;
    return points[i]+(points[i+1]-points[i])*(x-xs[i])/(xs[i+1]-xs[i]);
}
function lut(v){
    if(v.kind!=="levels"&&v.kind!=="curves")return null;
    const table=[];
    for(let x=0;x<256;x++)table.push(v.kind==="curves"?curve(v.points,x):v.outputBlack+(v.outputWhite-v.outputBlack)*Math.pow(clamp((x-v.inputBlack)/(v.inputWhite-v.inputBlack)),100/v.gamma));
    return table;
}
function isLayer(l){return l?.storageType==="adjustment";}
function validLayer(l){if(!isLayer(l))return !("adjustment" in l);return valid(l.adjustment)&&Array.isArray(l.content)&&!l.content.length&&(l.blendMode??"normal")==="normal"&&(!("clipBaseId" in l)||typeof l.clipBaseId==="string"&&/^(?:layer|folder)-[1-9][0-9]{0,8}$/.test(l.clipBaseId))&&!["protectAlpha","layerStyle","linkGroupId","coverageTint"].some(k=>k in l);}
function clamp(x){return Math.max(0,Math.min(1,x));}
function apply(rgba,v,opacity,mask=null){
    if(!valid(v)||!Number.isFinite(opacity)||opacity<0||opacity>1||!rgba||rgba.length%4||rgba.length>4194304*4)return false;
    if(mask){if(mask===rgba||mask.length!==rgba.length)return false;for(let i=0;i<mask.length;i+=4)if(mask[i+3]!==255||mask[i]!==mask[i+1]||mask[i]!==mask[i+2])return false;}
    if(!opacity)return true;
    if(v.version===2){
        const table=lut(v),total=v.red+v.green+v.blue;
        for(let i=0;i<rgba.length;i+=4){
            const amount=opacity*(mask?mask[i]/255:1);if(!rgba[i+3]||!amount)continue;
            const r=rgba[i],g=rgba[i+1],b=rgba[i+2],gray=table?0:(r*v.red+g*v.green+b*v.blue)/total;
            rgba[i]=Math.round(r*(1-amount)+(table?table[r]:gray)*amount);
            rgba[i+1]=Math.round(g*(1-amount)+(table?table[g]:gray)*amount);
            rgba[i+2]=Math.round(b*(1-amount)+(table?table[b]:gray)*amount);
        }
        return true;
    }
    if(!v.brightness&&!v.contrast&&!v.hue&&!v.saturation)return true;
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

if(typeof module!=="undefined")module.exports={defaults,defaultsFor,kinds,kind,valid,isLayer,validLayer,apply,curve,lut};
