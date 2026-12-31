// Organization-only settings. Exact mode IDs continue to dispatch through
// NetworkW; Last Used, Import, Settings and the Wi-Fi Hotspot child cannot be
// moved into another folder or removed by a layout preference.
var HARDWARE=["bluetooth","wifi","ethernet","infiniband","mobile","dsl"];
var VIRTUAL=["bond","bridge","ip-tunnel","macsec","team","vlan","wireguard"];
var VPN=["vpn-anyconnect","vpn-nc","vpn-gp","vpn-pulse","vpn-f5","vpn-fortinet","vpn-array","vpn-openvpn","vpn-ssh","vpn-vpnc"];
var IDS=HARDWARE.concat(VIRTUAL,VPN);
function clone(value){return JSON.parse(JSON.stringify(value))}
function title(raw){if(typeof raw!=="string")return "";const s=raw.trim();return s.length>0&&s.length<=36&&!/[<>\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/.test(s)?s:"";}
function defaults(){return {version:1,nextId:1,folders:[{id:"hardware",name:"Hardware",expanded:true,modeIds:HARDWARE.slice()},{id:"virtual",name:"Virtual",expanded:true,modeIds:VIRTUAL.slice()},{id:"vpn",name:"VPN",expanded:true,modeIds:VPN.slice()}]}}
function keys(v,expected){return !!v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).sort().join("|")===expected.slice().sort().join("|")}
function validate(doc){
    if(!keys(doc,["version","nextId","folders"])||doc.version!==1||!Number.isInteger(doc.nextId)||doc.nextId<1||doc.nextId>1000000||!Array.isArray(doc.folders)||doc.folders.length<1||doc.folders.length>20)return false;
    const ids=new Set(),names=new Set(),members=new Set();
    for(const f of doc.folders){
        if(!keys(f,["id","name","expanded","modeIds"])||typeof f.id!=="string"||!(/^(hardware|virtual|vpn|folder-[1-9][0-9]{0,5})$/.test(f.id))||f.id.startsWith("folder-")&&Number(f.id.slice(7))>=doc.nextId||ids.has(f.id)||!title(f.name)||title(f.name)!==f.name||names.has(f.name.toLowerCase())||typeof f.expanded!=="boolean"||!Array.isArray(f.modeIds))return false;
        ids.add(f.id);names.add(f.name.toLowerCase());
        for(const m of f.modeIds){if(!IDS.includes(m)||members.has(m))return false;members.add(m)}
    }
    return members.size===IDS.length;
}
function parse(raw){if(typeof raw!=="string"||raw.length>32768)return null;try{const d=JSON.parse(raw);return validate(d)?d:null;}catch(_){return null}}
function folderFor(doc,id){const mode=id==="hotspot"?"wifi":id;return doc.folders.find(f=>f.modeIds.includes(mode))?.id??""}
function visibleRows(doc,modes,forcedFolder=""){
    const byId=new Map(modes.map(m=>[m.id,m]));const rows=[];
    if(byId.has("last-used"))rows.push({kind:"mode",id:"last-used",label:byId.get("last-used").label});
    for(const f of doc.folders){const expanded=f.expanded||f.id===forcedFolder;rows.push({kind:"folder",id:f.id,label:f.name,expanded:expanded});if(!expanded)continue;
        for(const id of f.modeIds){if(byId.has(id))rows.push({kind:"mode",id:id,label:byId.get(id).label});if(id==="wifi"&&byId.has("hotspot"))rows.push({kind:"mode",id:"hotspot",label:byId.get("hotspot").label});}
    }
    // A future source mode cannot silently disappear because it is not yet
    // known by this version of the layout policy.
    for(const m of modes)if(!IDS.includes(m.id)&&m.id!=="last-used"&&m.id!=="hotspot")rows.push({kind:"mode",id:m.id,label:m.label});
    return rows;
}
function edit(doc,op,id,value,extra){
    if(!validate(doc))return null;
    const d=clone(doc),fs=d.folders,f=fs.find(x=>x.id===id);
    const unique=name=>!!title(name)&&!fs.some(x=>x.id!==id&&x.name.toLowerCase()===title(name).toLowerCase());
    if(op==="add"){if(fs.length>=20||d.nextId>=1000000||!unique(value))return null;fs.push({id:"folder-"+d.nextId++,name:title(value),expanded:true,modeIds:[]});}
    else if(!f)return null;
    else if(op==="expand"){if(typeof value!=="boolean"||f.expanded===value)return null;f.expanded=value;}
    else if(op==="rename"){if(!unique(value)||f.name===title(value))return null;f.name=title(value);}
    else if(op==="reorder-folder"){const a=fs.indexOf(f),b=a+value;if(![-1,1].includes(value)||b<0||b>=fs.length)return null;fs.splice(b,0,fs.splice(a,1)[0]);}
    else if(op==="move"){const target=fs.find(x=>x.id===extra),a=f.modeIds.indexOf(value);if(!target||target===f||a<0)return null;target.modeIds.push(f.modeIds.splice(a,1)[0]);}
    else if(op==="drop-mode"){
        if(!keys(extra,["folderId","anchor","side"])||!["before","after","append"].includes(extra.side)||typeof extra.anchor!=="string")return null;
        const target=fs.find(x=>x.id===extra.folderId),index=f.modeIds.indexOf(value);
        if(!target||index<0||extra.anchor===value||extra.side!=="append"&&!target.modeIds.includes(extra.anchor)||extra.side==="append"&&extra.anchor!=="")return null;
        f.modeIds.splice(index,1);
        const at=extra.side==="append"?target.modeIds.length:target.modeIds.indexOf(extra.anchor)+(extra.side==="after"?1:0);
        target.modeIds.splice(at,0,value);
        if(JSON.stringify(d)===JSON.stringify(doc))return null;
    }
    else if(op==="reorder-mode"){const a=f.modeIds.indexOf(value),b=a+extra;if(a<0||![-1,1].includes(extra)||b<0||b>=f.modeIds.length)return null;f.modeIds.splice(b,0,f.modeIds.splice(a,1)[0]);}
    else if(op==="remove"){if(fs.length===1)return null;const target=fs.find(x=>x.id===value);if(f.modeIds.length&&(!target||target===f)||!f.modeIds.length&&value!=="")return null;if(target)target.modeIds=target.modeIds.concat(f.modeIds);fs.splice(fs.indexOf(f),1);}
    else return null;
    return validate(d)?d:null;
}
