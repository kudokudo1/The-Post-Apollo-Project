.pragma library
function account(v){return typeof v==="string"&&/^[1-9][0-9]{0,19}$/.test(v)?v:"";}
function stamp(v){return typeof v==="string"&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(v)&&Number.isFinite(Date.parse(v))?v:"";}
function key(a,t){return account(a)&&account(t)?a+":"+t:"";}
function receipt(raw){
    const r=raw||{},seen={};
    const entries=Object.entries(r.seen||{}).filter(([k,v])=>/^[1-9][0-9]{0,19}:[1-9][0-9]{0,19}$/.test(k)&&stamp(v));
    entries.sort((a,b)=>a[1].localeCompare(b[1]));
    for(const [k,v] of entries.slice(-512))seen[k]=v;
    return {account:account(r.account),modified:typeof r.modified==="string"&&r.modified.length<=40?r.modified:"",
        nextAt:Number.isSafeInteger(r.nextAt)&&r.nextAt>0?r.nextAt:0,seen:seen};
}
function record(a,item){
    const k=key(a,item?.thread),s=stamp(item?.updated),repo=item?.repository;
    if(!k||!s||typeof repo!=="string"||!/^[A-Za-z0-9][A-Za-z0-9-]{0,38}\/[A-Za-z0-9_.-]{1,100}$/.test(repo)||repo.split("/").some(p=>p==="."||p==="..")
        ||!["Issue","PullRequest"].includes(item.kind)||!Number.isSafeInteger(item.number)||item.number<=0||
        typeof item.title!=="string"||!item.title.trim()||item.title.length>1024||/[\x00-\x1f]/.test(item.title)||
        typeof item.reason!=="string"||!/^[a-z][a-z_]{0,63}$/.test(item.reason))return null;
    return {id:"github-feed-"+a+"-"+item.thread+"-"+s,source:"GITHUB",sourceId:"github",category:"internal",severity:"normal",
        title:item.title,message:repo+" #"+item.number+" // "+item.reason.replace(/_/g," ").toUpperCase(),
        tags:["github","notification-feed",item.kind==="Issue"?"issue":"pull-request"],
        context:{origin:"github-feed",domain:"git",eventType:"github-notification-feed",
            accountId:a,threadId:item.thread,observedAtUtc:s,repository:repo,
            issueNumber:item.kind==="Issue"?item.number:0,pullRequestNumber:item.kind==="PullRequest"?item.number:0}};
}
function destination(r){
    const c=r?.context||{};
    if(r?.sourceId!=="github"||r.category!=="internal"||c.origin!=="github-feed"||c.eventType!=="github-notification-feed"||c.domain!=="git")return "";
    const issue=c.issueNumber,pull=c.pullRequestNumber;
    if(!(issue===0&&Number.isSafeInteger(pull)&&pull>0)&&!(pull===0&&Number.isSafeInteger(issue)&&issue>0))return "";
    const candidate=record(c.accountId,{thread:c.threadId,updated:c.observedAtUtc,repository:c.repository,
        title:r.title,kind:pull?"PullRequest":"Issue",number:pull||issue,reason:"verified"});
    return candidate&&candidate.id===r.id?"https://github.com/"+c.repository+"/"+(pull?"pull/":"issues/")+(pull||issue):"";
}
function accept(prior,result,now){
    const r=receipt(prior),seconds=result?.seconds;
    if(!Number.isSafeInteger(seconds)||seconds<60||seconds>1e12)return null;
    r.nextAt=Math.max(r.nextAt,Math.min(Number.MAX_SAFE_INTEGER,Math.floor(now+seconds*1000)));
    const status=result.status;
    if(!["READY","NOT MODIFIED"].includes(status))return {receipt:r,events:[]};
    const a=account(result.account);
    if(!a||(r.account&&r.account!==a)||!Array.isArray(result.items)||result.items.length>50)return null;
    r.account=a;r.modified=typeof result.modified==="string"&&result.modified.length<=40?result.modified:"";
    const events=[];
    // Oldest first so newer actual updates remain visible at the top of Hub.
    for(const item of result.items.slice().sort((l,h)=>String(l?.updated).localeCompare(String(h?.updated)))){
        const event=record(a,item),k=key(a,item?.thread);
        if(!event||r.seen[k]&&r.seen[k]>=item.updated)continue;
        r.seen[k]=item.updated;events.push(event);
    }
    return {receipt:receipt(r),events:events};
}
