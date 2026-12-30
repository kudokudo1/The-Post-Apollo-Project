.pragma library

// Explicit sender-supplied bounded thumbnail metadata only. Neither native
// app artwork/contact avatars nor message text are attachment evidence.
// No filesystem path, URL, renderer fetch, original image or provider call.
const MAX_ITEMS=12;
const MAX_PNG_BASE64=32768;
const MAX_JSON=MAX_ITEMS*(MAX_PNG_BASE64+96)+128;
const ALPHABET="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
function bytes(value){
    if(typeof value!=="string"||!value.length||value.length>MAX_PNG_BASE64
            ||value.length%4!==0||!/^[A-Za-z0-9+/]+={0,2}$/.test(value))return null;
    const out=[];
    for(let i=0;i<value.length;i+=4){
        const a=ALPHABET.indexOf(value[i]),b=ALPHABET.indexOf(value[i+1]);
        const c=value[i+2]==="="?-1:ALPHABET.indexOf(value[i+2]);
        const d=value[i+3]==="="?-1:ALPHABET.indexOf(value[i+3]);
        if(a<0||b<0||(c<0&&d>=0))return null;
        out.push((a<<2)|(b>>4));
        if(c>=0)out.push(((b&15)<<4)|(c>>2));
        if(d>=0)out.push(((c&3)<<6)|d);
    }
    return out;
}
function u32(a,p){return a[p]*16777216+a[p+1]*65536+a[p+2]*256+a[p+3];}
function typeAt(a,p){return String.fromCharCode(a[p],a[p+1],a[p+2],a[p+3]);}
function png(value){
    const a=bytes(value);
    if(!a||a.length<45||![137,80,78,71,13,10,26,10].every((b,i)=>a[i]===b))return "";
    let p=8, count=0,hasData=false;
    while(p+12<=a.length&&++count<=64){
        const n=u32(a,p),kind=typeAt(a,p+4);
        if(n>a.length-p-12)return "";
        if(count===1){
            if(kind!=="IHDR"||n!==13)return "";
            const w=u32(a,p+8),h=u32(a,p+12);
            // Small, already-normalized RGB/RGBA PNG only. Reject resource
            // loaders, animation, compressed metadata and arbitrary formats.
            if(w<1||h<1||w>160||h>160||a[p+16]!==8
                    ||(a[p+17]!==2&&a[p+17]!==6)||a[p+18]!==0||a[p+19]!==0||a[p+20]!==0)return "";
        }else if(kind==="IDAT"){if(!n)return "";hasData=true;}
        else if(kind==="IEND"){return n===0&&hasData&&p+12===a.length?value:"";}
        else if(!["sRGB","gAMA","pHYs","cHRM"].includes(kind))return "";
        p+=n+12;
    }
    return "";
}
function parse(value,category){
    if(String(category||"").toLowerCase()!=="im.received"||typeof value!=="string"
            ||!value.length||value.length>MAX_JSON)return null;
    let parsed;
    try{parsed=JSON.parse(value);}catch(_){return null;}
    if(!parsed||typeof parsed!=="object"||Array.isArray(parsed)
            ||!["count,items,version","attachmentOnly,count,items,version"].includes(Object.keys(parsed).sort().join(","))
            ||(parsed.attachmentOnly!==undefined&&typeof parsed.attachmentOnly!=="boolean")||parsed.version!==1
            ||!Number.isSafeInteger(parsed.count)||parsed.count<1||parsed.count>1000
            ||!Array.isArray(parsed.items)||parsed.items.length>MAX_ITEMS)return null;
    const items=[],seen={};
    for(const item of parsed.items){
        if(!item||typeof item!=="object"||Array.isArray(item)
                ||Object.keys(item).sort().join(",")!=="index,png"
                ||!Number.isSafeInteger(item.index)||item.index<1||item.index>parsed.count||seen[item.index])return null;
        seen[item.index]=true;
        const data=png(item.png);
        if(!data)return null;
        items.push({index:item.index,png:data});
    }
    items.sort((a,b)=>a.index-b.index);
    const normalized={version:1,count:parsed.count,items:items};
    if(parsed.attachmentOnly===true)normalized.attachmentOnly=true;
    return normalized;
}
function normalize(value,category){
    const payload=parse(value,category);
    return payload?JSON.stringify(payload):"";
}
function countOnly(value,category){
    const payload=parse(value,category);
    if(!payload)return "";
    const count={version:1,count:payload.count,items:[]};
    if(payload.attachmentOnly===true)count.attachmentOnly=true;
    return JSON.stringify(count);
}

// Empty content is intrinsically image-only. Nonempty text is never
// inferred from wording alone: require producer-declared attachmentOnly
// AND the exact count label consistent with the admitted envelope.
function imageOnly(value,body){
    const p=parse(value,"im.received");if(!p)return false;
    const b=String(body??"").trim();
    return !b||(p.attachmentOnly===true&&b.toLowerCase()===p.count+" "+(p.count===1?"photo":"photos"));
}
