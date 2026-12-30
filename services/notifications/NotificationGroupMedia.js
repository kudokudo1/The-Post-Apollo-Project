.pragma library
.import "NotificationAttachmentPreview.js" as Thumbnail
.import "NotificationScopePolicy.js" as Scope

// Source-declared group metadata only, strictly presentation. This grants
// no contact lookup, read, send, routing or identity authority.
function name(value){return typeof value==="string"?value.trim().replace(/[\u0000-\u001f\u007f]/g,"").slice(0,120):"";}
function group(scope){
    const s=scope||{},kind=Scope.conversationKind(s.conversationType);
    if(kind&&kind!=="group")return null;
    const explicit=Scope.stableId(s.groupId),conversation=kind==="group"?Scope.stableId(s.conversationId):"";
    if(explicit&&conversation&&explicit!==conversation)return null;
    if(!explicit&&kind!=="group")return null;
    return {id:explicit||conversation,name:name(s.groupName||s.conversationName),senderId:Scope.stableId(s.senderId||s.contactId),sender:name(s.senderName||s.contactName)};
}
function parse(value,scope){
    const g=group(scope);if(!g?.id||typeof value!=="string"||!value.length||value.length>165000)return null;
    let p;try{p=JSON.parse(value);}catch(_){return null;}
    if(!p||p.version!==1||p.groupId!==g.id||Object.keys(p).some(k=>!["version","groupId","avatarPng","memberCount","members"].includes(k)))return null;
    const avatar=p.avatarPng===undefined?"":Thumbnail.png(p.avatarPng);
    if(p.avatarPng!==undefined&&!avatar)return null;
    const members=p.members===undefined?[]:p.members;
    if(!Array.isArray(members)||members.length>4)return null;
    const count=p.memberCount===undefined?members.length:p.memberCount;
    if(!Number.isSafeInteger(count)||count<members.length||count>1000)return null;
    const seen=new Set(),out=[];
    for(const row of members){
        if(!row||typeof row!=="object"||Array.isArray(row)||typeof row.id!=="string"||Object.keys(row).some(k=>!["id","name","avatarPng"].includes(k)))return null;
        const id=Scope.stableId(row.id),label=name(row.name),png=row.avatarPng===undefined?"":Thumbnail.png(row.avatarPng);
        if(!id||seen.has(id)||(row.avatarPng!==undefined&&!png))return null;
        seen.add(id);const member={id:id,name:label};if(png)member.avatarPng=png;out.push(member);
    }
    const normalized={version:1,groupId:g.id,memberCount:count,members:out};if(avatar)normalized.avatarPng=avatar;return normalized;
}
function normalize(value,scope){const p=parse(value,scope);return p?JSON.stringify(p):"";}
function metadataOnly(value,scope){const p=parse(value,scope);return p?JSON.stringify({version:1,groupId:p.groupId,memberCount:p.memberCount,members:p.members.map(m=>({id:m.id,name:m.name}))}):"";}
function describe(scope,value){const g=group(scope);if(!g)return null;g.media=parse(value,scope);return g;}
function titleFor(groupInfo,fallback){return groupInfo?.id&&groupInfo.name&&groupInfo.senderId&&groupInfo.sender?groupInfo.name+" // "+groupInfo.sender:String(fallback||"");}
