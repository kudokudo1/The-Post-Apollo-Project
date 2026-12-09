// Bounded, one-pass READ session. No persistent cache or retry.
.pragma library
function references(segments) {
    if (!Array.isArray(segments)) return [];
    const refs=[];
    for (const row of segments) {
        if (row.kind!=="attachment") continue;
        if (typeof row.ref!=="string" || !/^asset:[0-9a-f]{64}\.(png|svg)$/.test(row.ref)) return [];
        if (!refs.includes(row.ref)) refs.push(row.ref);
        if (refs.length>32) return [];
    }
    return refs;
}
function receiptMatches(ref,receipt) {
    return receipt && receipt.ref===ref && Number.isInteger(receipt.bytes) &&
        receipt.bytes>0 && receipt.bytes<=2097152 && typeof receipt.base64==="string" &&
        receipt.base64.length===4*Math.ceil(receipt.bytes/3) &&
        /^[A-Za-z0-9+/]+={0,2}$/.test(receipt.base64) &&
        (receipt.base64.endsWith("==")?2:receipt.base64.endsWith("=")?1:0)===(3-receipt.bytes%3)%3;
}


// Read only the bounded header of an already admitted receipt. Never decode
// the full image just to obtain its intrinsic dimensions.
function previewGeometry(ref,receipt) {
    if(!receipt || receipt.ref!==ref || typeof receipt.base64!=="string") return null;
    const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const prefix=receipt.base64.slice(0,ref.endsWith(".png")?32:16384);
    let bits=0,value=0,header="";
    for(const ch of prefix) {
        if(ch==="=") break;
        const n=alphabet.indexOf(ch);
        if(n<0) return null;
        value=(value<<6)|n;bits+=6;
        if(bits>=8) {bits-=8;header+=String.fromCharCode((value>>bits)&255);}
    }
    let w,h;
    if(ref.endsWith(".png")) {
        if(header.length<24 || header.slice(0,8)!=="\x89PNG\r\n\x1a\n" || header.slice(12,16)!=="IHDR") return null;
        const u32=i=>header.charCodeAt(i)*16777216+header.charCodeAt(i+1)*65536+header.charCodeAt(i+2)*256+header.charCodeAt(i+3);
        w=u32(16);h=u32(20);
        if(w>4096 || h>4096 || w*h>8388608) return null;
    } else if(ref.endsWith(".svg")) {
        const tag=/^\s*(?:<\?xml[^?]*\?>\s*)?<(?:(?:[A-Za-z_][\w.-]*):)?svg(?=\s|>)([^>]*?)>/.exec(header);
        if(!tag) return null;
        const attr=name=>{
            const m=new RegExp("\\s"+name+"\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')").exec(tag[1]);
            return m?(m[1]===undefined?m[2]:m[1]):null;
        };
        const width=attr("width"),height=attr("height");
        if(width!==null && height!==null) {
            w=Number(width.replace(/px$/,""));h=Number(height.replace(/px$/,""));
        } else if(width===null && height===null) {
            const box=attr("viewBox");
            if(box===null) return null;
            const v=box.trim().split(/[\s,]+/).map(Number);
            if(v.length!==4) return null;
            w=v[2];h=v[3];
        } else return null;
        if(w>1024 || h>1024) return null;
    } else return null;
    if(!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0) return null;
    const scale=Math.min(1,640/Math.max(w,h));
    return {width:Math.max(1,Math.round(w*scale)),height:Math.max(1,Math.round(h*scale)),ratio:h/w};
}
