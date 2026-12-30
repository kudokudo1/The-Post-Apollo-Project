.pragma library

// Bounded local animation authoring document. Times are normalized permille;
// each destination key chooses the easing of its incoming segment. No runtime
// schema, executable code, compositor geometry or external effect authority.
var tracks=["opacity","scale","x","y","rotation"];
var bounds={opacity:[0,1000],scale:[100,2000],x:[-1000,1000],y:[-1000,1000],rotation:[-360,360]};
var easings=["linear","in-quad","out-cubic","in-out-quad","hold"];
var maxKeys=12;
function exact(v,k){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).sort().join(",")===k.slice().sort().join(",");}
function integer(v,a,b){return Number.isInteger(v)&&v>=a&&v<=b;}
function key(t,v,e){return {time:t,value:v,easing:e};}
function initial(){
    return {version:1,durationMs:1000,tracks:{
        opacity:[key(0,0,"linear"),key(1000,1000,"out-cubic")],
        scale:[key(0,800,"linear"),key(1000,1000,"out-cubic")],
        x:[key(0,0,"linear"),key(1000,0,"linear")],
        y:[key(0,0,"linear"),key(1000,0,"linear")],
        rotation:[key(0,0,"linear"),key(1000,0,"linear")]
    }};
}
function valid(v){
    if(!exact(v,["version","durationMs","tracks"])||v.version!==1||!integer(v.durationMs,100,5000)||!exact(v.tracks,tracks))return false;
    return tracks.every(track=>{
        const rows=v.tracks[track],b=bounds[track];
        return Array.isArray(rows)&&rows.length>=2&&rows.length<=maxKeys&&
            rows.every((row,i)=>exact(row,["time","value","easing"])&&integer(row.time,0,1000)
                &&integer(row.value,b[0],b[1])&&easings.includes(row.easing)
                &&(i===0||row.time>rows[i-1].time))&&rows[0].time===0&&rows[rows.length-1].time===1000;
    });
}
function clone(v){return JSON.parse(JSON.stringify(v));}
function ease(p,e){
    if(e==="hold")return p>=1?1:0;
    if(e==="in-quad")return p*p;
    if(e==="out-cubic"){const q=1-p;return 1-q*q*q;}
    if(e==="in-out-quad")return p<.5?2*p*p:1-Math.pow(-2*p+2,2)/2;
    return p;
}
function valueAt(rows,t){
    const p=Math.min(1000,Math.max(0,t));
    if(p<=rows[0].time)return rows[0].value;
    for(let i=1;i<rows.length;i++){
        const lo=rows[i-1],hi=rows[i];
        if(p<=hi.time){const k=ease((p-lo.time)/(hi.time-lo.time),hi.easing);return lo.value+(hi.value-lo.value)*k;}
    }
    return rows[rows.length-1].value;
}
function sample(doc,t){
    if(!valid(doc)||!Number.isFinite(t))return null;
    const result={};for(const track of tracks)result[track]=valueAt(doc.tracks[track],t);
    return result;
}
function change(doc,track,op,t,value){
    if(!valid(doc)||!tracks.includes(track)||!integer(t,0,1000))return null;
    const out=clone(doc),rows=out.tracks[track],i=rows.findIndex(k=>k.time===t),b=bounds[track];
    if(op==="add"){
        if(i>=0||rows.length>=maxKeys||t===0||t===1000)return null;
        rows.push(key(t,Math.round(valueAt(rows,t)),"linear"));
    }else if(op==="remove"){
        if(i<1||i===rows.length-1)return null;
        rows.splice(i,1);
    }else if(op==="time"){
        if(i<1||i===rows.length-1||!integer(value,1,999)||rows.some((k,j)=>j!==i&&k.time===value))return null;
        rows[i].time=value;
    }else if(op==="value"){
        if(i<0||!integer(value,b[0],b[1]))return null;rows[i].value=value;
    }else if(op==="easing"){
        if(i<1||!easings.includes(value))return null;rows[i].easing=value;
    }else return null;
    rows.sort((a,b)=>a.time-b.time);
    return valid(out)?out:null;
}
function duration(doc,ms){if(!valid(doc)||!integer(ms,100,5000))return null;const out=clone(doc);out.durationMs=ms;return out;}
function ordered(v){
    if(Array.isArray(v))return v.map(ordered);
    if(v!==null&&typeof v==="object"){const out={};for(const k of Object.keys(v).sort())out[k]=ordered(v[k]);return out;}
    return v;
}
function fingerprint(v){return JSON.stringify(ordered(v));}
function sourceInfo(id,event){
    if(!["sway-default","sway-crt","sway-inherit","weather-motion"].includes(id)||!["open","close","move","resize"].includes(event))return null;
    if(id==="weather-motion")return {id,event,durationMs:300,title:"Weather module motion",description:"Thermometer level: In/Out Quad; liquid color: 300ms native ColorAnimation. Local data event, not window motion.",copyable:false,scrubbable:false};
    const crt=id==="sway-crt"&&(event==="open"||event==="close");
    return {id,event,durationMs:250,title:id==="sway-crt"?"SwayPX CRT":id==="sway-inherit"?"SwayPX Inherit → Default":"SwayPX Default",description:crt?"Native CRT height-only expansion / collapse and final line hold; independent dimensions not representable by uniform Scale.":event==="move"?"Native cubic position along local normalized example; no window movement.":"Native cubic opacity/uniform pop-scale and local geometry; pop factor 0.8.",copyable:!crt,scrubbable:true};
}
function originValid(o){return exact(o,["id","event","sourceRevision","configRevision"])&&["sway-default","sway-crt","sway-inherit"].includes(o.id)&&["open","close","move","resize"].includes(o.event)&&!(o.id==="sway-crt"&&["open","close"].includes(o.event))&&o.sourceRevision==="6592ad5f"&&o.configRevision==="2a6e0bf4";}
function factory(id,event){
    const meta=sourceInfo(id,event);if(!meta?.copyable)return null;
    const r=initial();r.durationMs=meta.durationMs;
    const pair=(a,b,e="linear")=>[key(0,a,"linear"),key(1000,b,e)];
    r.tracks.opacity=event==="open"?pair(0,1000,"out-cubic"):event==="close"?pair(1000,0,"out-cubic"):pair(1000,1000);
    r.tracks.scale=event==="open"||event==="resize"?pair(800,1000,"out-cubic"):event==="close"?pair(1000,800,"out-cubic"):pair(1000,1000);
    r.tracks.x=event==="move"?pair(-1000,1000,"out-cubic"):pair(0,0);
    return {recipe:r,origin:{id,event,sourceRevision:"6592ad5f",configRevision:"2a6e0bf4"}};
}
function admitted(entry){
    const d=entry?.document,r=entry?.ref;
    return !!entry&&typeof entry.name==="string"&&entry.name.length>0&&((d?.version===1&&exact(d,["kind","version","id","revision","recipe"]))||(d?.version===2&&exact(d,["kind","version","id","revision","recipe","origin"])&&originValid(d.origin)))
        &&d.kind==="hologram-animation"&&valid(d.recipe)&&
        exact(r,["domain","id","version","revision","sha256"])&&r.domain==="authoring-animation"&&r.version===d.version
        &&typeof r.id==="string"&&/^[a-z][a-z0-9-]{0,63}$/.test(r.id)&&r.id===d.id&&r.revision===d.revision&&integer(r.revision,1,Number.MAX_SAFE_INTEGER)
        &&typeof r.sha256==="string"&&/^[0-9a-f]{64}$/.test(r.sha256);
}
