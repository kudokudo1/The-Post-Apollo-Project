.pragma library

// Native identity is a pin on this particular live native object's declared
// source scope, not authentication of a third-party process. Never match text
// or resurrect an archived event by its title, sender name, or OS ID.
function nativeScope(record){
    const r=record||{},scope=(r.context||{}).notificationScope||{};
    const ids=["accountId","conversationId","threadId","channelId","serverId","groupId","contactId","senderId"];
    return JSON.stringify([String(r.sourceId||""),String(r.source||""),String(r.websiteHost||""),...ids.map(k=>String(scope[k]||""))]);
}
function nativeRevision(previous,incoming,now){
    if(nativeScope(previous)!==nativeScope(incoming))return null;
    const r=Object.assign({},previous,incoming);
    for(const key of ["id","notificationId","createdAt","expiresAt","state","resolvedAt","dismissedAt","inlineReplyReceipt","logicalSource","logicalKey","rollingKind"])
        r[key]=previous[key];
    // A prior captured artwork is invalid when the native resource changes.
    if(String(previous.image||"")!==String(incoming.image||""))r.imagePreview="";
    else r.imagePreview=previous.imagePreview||"";
    r.eventRevision=Math.max(1,Number(previous.eventRevision)||1)+1;r.updatedAt=now;
    return r;
}
function weatherTopic(record){
    const r=record||{},c=r.context||{},day=String(c.localDay||"");
    return r.sourceId==="weather-brief"&&c.eventType==="weather-daily-report"&&/^\d{4}-\d{2}-\d{2}$/.test(day)
        &&String(r.id||"")==="apollo-weather-report-"+day?day:"";
}
function sourceTime(value){const t=Date.parse(String(value||""));return Number.isFinite(t)?t:0;}
function weatherRevision(previous,incoming,now){
    const key=weatherTopic(incoming);if(!key)return null;
    const prior=previous||null,c=incoming.context||{},p=prior?.context||{};
    if(prior&&weatherTopic(prior)!==key)return null;
    const weather=sourceTime(c.observedAtUtc),aqi=sourceTime(c.aqiObservedAtUtc),oldWeather=sourceTime(p.observedAtUtc),oldAqi=sourceTime(p.aqiObservedAtUtc);
    if(!weather||weather<oldWeather||aqi<oldAqi)return null;
    if(prior&&weather===oldWeather&&aqi===oldAqi&&String(prior.message||"")===String(incoming.message||"")&&JSON.stringify(prior.metrics||{})===JSON.stringify(incoming.metrics||{}))return null;
    const r=Object.assign({},prior||{},incoming,{logicalSource:"internal:weather-brief",logicalKey:key,rollingKind:"trusted-topic",eventRevision:prior?Math.max(1,Number(prior.eventRevision)||1)+1:1,updatedAt:now});
    if(prior)for(const k of ["id","notificationId","createdAt","expiresAt","state","resolvedAt","dismissedAt","inlineReplyReceipt"])r[k]=prior[k];
    return r;
}
function tombstones(value){return [...new Set((Array.isArray(value)?value:[]).filter(v=>typeof v==="string"&&/^apollo-weather-report-\d{4}-\d{2}-\d{2}$/.test(v)))].sort().slice(-90);}
