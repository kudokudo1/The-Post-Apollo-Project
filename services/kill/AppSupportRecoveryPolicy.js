.pragma library
// Read-only admission for the existing Kill Restart gate. The notification
// producer never receives this action owner; the helper independently
// rechecks all evidence before the fixed manager operation.
const SERVICE="gtk-file-picker";
const COMM="xdg-desktop-por";
const MAX_REVIEW_MS=90000;
function matchingService(observation,pid,birth,comm) {
    const identity=observation?.serviceIdentity;
    return !!identity&&identity.pid===pid&&identity.startTicks===birth&&identity.comm===comm
        &&Number.isSafeInteger(pid)&&pid>1&&Number.isSafeInteger(birth)&&birth>0&&comm===COMM;
}
function reviewReceipt(observation,now,pid,birth,comm) {
    const r=observation?.recovery;
    if(!matchingService(observation,pid,birth,comm)||!r||r.serviceId!==SERVICE
            ||r.pid!==pid||r.startTicks!==birth||r.comm!==comm
            ||!Number.isSafeInteger(r.observedAtMs)||r.observedAtMs!==observation.observedAtMs
            ||!Number.isSafeInteger(now)||now<r.observedAtMs||now-r.observedAtMs>MAX_REVIEW_MS
            ||!Number.isSafeInteger(r.pendingRequests)||r.pendingRequests<=0||r.pendingRequests>256
            ||r.pendingRequests!==observation.pendingRequests||observation.verifiedOwnerRequests!==r.pendingRequests
            ||observation.recentTimeouts<2||!Array.isArray(observation.apps)||observation.apps.length===0
            ||observation.apps.some(app=>!app||!["ChatGPT","Brave"].includes(app.label)
                ||!Number.isSafeInteger(app.requests)||app.requests<=0)
            ||observation.apps.reduce((sum,app)=>sum+app.requests,0)!==r.pendingRequests
            ||typeof r.digest!=="string"||!/^[0-9a-f]{64}$/.test(r.digest)
            ||typeof r.serviceDigest!=="string"||!/^[0-9a-f]{64}$/.test(r.serviceDigest))return null;
    return {serviceId:SERVICE,pid,startTicks:birth,comm,digest:r.digest,serviceDigest:r.serviceDigest,
        pendingRequests:r.pendingRequests,observedAtMs:r.observedAtMs};
}
