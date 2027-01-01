.pragma library
// History only. Never (0) and enabled=false are independent off states.
function days(v){return Number.isSafeInteger(v)&&v>=0&&v<=365?v:0;}
function stamp(v){return Number.isSafeInteger(v)&&v>0?v:0;}
function policy(v){
    const d=days(v?.days),since=stamp(v?.since);
    return {days:d,enabled:v?.enabled===true,keepFavorites:v?.keepFavorites!==false,since:since};
}
function active(v){return v.enabled&&v.days>0&&v.since>0;}
function ageStamp(entry){
    return Math.max(stamp(entry?.createdAt),stamp(entry?.updatedAt),stamp(entry?.resolvedAt),stamp(entry?.dismissedAt));
}
function eligible(entry,v,now,blocked,favorite,includeExisting=false){
    if(!active(v)||!stamp(now)||blocked||(v.keepFavorites&&favorite))return false;
    const t=ageStamp(entry);
    return typeof entry?.id==="string"&&entry.id!==""&&t>0&&t<=now
        &&(includeExisting||t>=v.since)&&now-t>=v.days*86400000;
}
function clockDiscontinuity(previous,now){
    return stamp(previous)>0&&(!stamp(now)||now<previous||now-previous>180000);
}
