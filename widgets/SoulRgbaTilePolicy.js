// One immutable lossless RGB(A) raster source per layer; pure receipt and
// native readback transport checks. Artwork authority remains the owner.
function receipt(m){
    if(!m||m.kind!=="rgba-tiled"||m.version!==1||Object.keys(m).sort().join(",")!=="height,kind,sha256,tiles,version,width"||!/^[0-9a-f]{64}$/.test(m.sha256)||!Number.isInteger(m.width)||!Number.isInteger(m.height)||m.width<8||m.height<8||m.width>8192||m.height>8192||m.width*m.height>16000000||!Array.isArray(m.tiles))return false;
    const cols=Math.ceil(m.width/256),rows=Math.ceil(m.height/256);
    return m.tiles.length===cols*rows&&m.tiles.every((t,i)=>{const x=i%cols*256,y=Math.floor(i/cols)*256;return t&&/^[0-9a-f]{64}$/.test(t.sha256)&&t.x===x&&t.y===y&&t.width===Math.min(256,m.width-x)&&t.height===Math.min(256,m.height-y);});
}
function mark(l){return l?.content?.length===1&&l.content[0]?.kind==="rgba-tiled"?l.content[0]:null;}
function sources(m,paths){return receipt(m)&&!!paths&&m.tiles.every(t=>typeof paths[t.sha256]==="string"&&paths[t.sha256].startsWith("file:"));}
function boardValid(b){const ls=b.layers??[],tiled=ls.filter(l=>l.content.some(m=>m.kind==="rgba-tiled"));if(!tiled.length)return true;return b.metadata?.colorExpression==="RGB"&&tiled.length<=32&&b.width*b.height*tiled.length<=128000000&&tiled.every(l=>l.storageType==="raster"&&receipt(mark(l))&&mark(l).width===b.width&&mark(l).height===b.height);}
function encode(bytes,w,h){
    if(!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w>512||h>512||bytes?.length!==w*h*4)return null;
    return encodeBytes(bytes);
}
function encodeBytes(bytes){
    const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out="";
    for(let i=0;i<bytes.length;i+=3){const a=bytes[i],b=i+1<bytes.length?bytes[i+1]:0,c=i+2<bytes.length?bytes[i+2]:0;
        if(![a,b,c].every(v=>Number.isInteger(v)&&v>=0&&v<=255))return null;
        const v=(a<<16)|(b<<8)|c;out+=chars[(v>>18)&63]+chars[(v>>12)&63]+(i+1<bytes.length?chars[(v>>6)&63]:"=")+(i+2<bytes.length?chars[v&63]:"=");
    }
    return out;
}
if(typeof module!=="undefined")module.exports={receipt,mark,sources,boardValid,encode,encodeBytes};
