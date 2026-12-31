.pragma library
.import "../services/favorites/FavoritesResourcePolicy.js" as Resource
var PREFIX="fav1:local:network:";
function profileKey(id){return typeof id==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)?Resource.identityKey("network","profile",id.toLowerCase()):"";}
function wifiKey(ssid,security){
    if(typeof ssid!=="string"||!ssid.trim()||/[\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/.test(ssid)||!["open","owe","personal","sae","enterprise","legacy"].includes(security))return "";
    try{if(encodeURIComponent(ssid).replace(/%[0-9A-F]{2}/g,"x").length>32)return "";}catch(_){return "";}
    return Resource.identityKey("network","wifi-observation",JSON.stringify([ssid,security]));}
function bluetoothKey(mac){return typeof mac==="string"&&/^(?:[0-9a-f]{2}:){5}[0-9a-f]{2}$/i.test(mac)?Resource.identityKey("network","bluetooth-observation",mac.toUpperCase()):""}
function decode(key){
    if(typeof key!=="string"||!key.startsWith(PREFIX))return null;
    const colon=key.indexOf(":",PREFIX.length),kind=key.slice(PREFIX.length,colon);let raw;
    try{raw=decodeURIComponent(key.slice(colon+1));}catch(_){return null;}
    if(kind==="profile"&&profileKey(raw)===key)return {kind,id:raw,key};
    if(kind==="bluetooth-observation"&&bluetoothKey(raw)===key)return {kind,address:raw,key};
    if(kind==="wifi-observation"){try{const a=JSON.parse(raw);if(Array.isArray(a)&&a.length===2&&wifiKey(a[0],a[1])===key)return {kind,ssid:a[0],security:a[1],key};}catch(_){}}
    return null;
}
function rows(keys,inventory,observed){
    const profiles=inventory?.savedProfiles??[],out=[];
    for(const key of keys??[]){
        const ref=decode(key);if(!ref)continue;
        if(ref.kind==="profile"){
            const matches=profiles.filter(r=>profileKey(r.id)===key&&r.favoriteEligible!==false);
            if(matches.length===1)out.push(Object.assign({},matches[0],{favoriteKey:key}));
            else out.push({favoriteKey:key,name:"Saved profile unavailable",modeId:"",active:false,editable:false,unavailable:true});
        }else if(ref.kind==="wifi-observation"){
            const live=(observed??[]).some(r=>r.key===key);
            out.push({favoriteKey:key,name:ref.ssid,modeId:"wifi",active:false,editable:false,observation:true,observed:live,security:ref.security});
        }else out.push({favoriteKey:key,name:"Bluetooth device // "+ref.address,modeId:"bluetooth",active:false,editable:false,observation:true,observed:false});
    }
    return out;
}
