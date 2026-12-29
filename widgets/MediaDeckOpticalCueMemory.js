.pragma library

// Pure PX-9 remembered positions, not playback authority. Only a currently
// verified seat supplies the key. Never invent identity from a display title,
// bare catalog path, or queue id outside its exact live player epoch.
const capacity=256;
function fileKey(kind, uri, identity) {
    if (!["dvd","take","shelf-audio","px9-data-cdr-written"].includes(kind)
            || typeof uri!=="string" || uri.length>4096 || !uri.startsWith("file:///")
            || typeof identity!=="string" || !/^[0-9]+(?::[0-9]+){4}$/.test(identity))
        return "";
    return JSON.stringify(["file",kind,uri,identity]);
}
function dvdKey(media) {
    return fileKey("dvd",media?.uri,media?.identity);
}
function privateKey(media,ticket,peer) {
    if (!media || !Array.isArray(ticket) || ticket.length!==3 || typeof peer!=="string" || !peer
            || ticket[1]!==(media.shelfSource?.uri ?? media.ref) || ticket[2]!==media.identity)
        return "";
    const kind=media.writtenReceipt ? "px9-data-cdr-written" : media.shelfSource ? "shelf-audio" : "take";
    return fileKey(kind,ticket[1],ticket[2]);
}
function catalogKey(seat) {
    const r=seat?.ref;
    if (!r || r.source!=="local-mpd" || r.kind!=="track" || typeof r.id!=="string" || !r.id
            || r.id.length>4096 || typeof seat.route!=="string" || !seat.route
            || typeof seat.epoch!=="string" || !seat.epoch || typeof seat.queueId!=="string"
            || !seat.queueId || !/^[0-9]+$/.test(seat.queueId))
        return "";
    return JSON.stringify(["catalog-session",seat.route,seat.epoch,seat.queueId,r.source,r.kind,r.id]);
}
function slots(rows,key) {
    const entry=key && rows.find(row=>row.key===key);
    return entry ? entry.slots : [-1,-1,-1];
}
function remember(rows,key,index,position,duration) {
    if (!key || !Number.isInteger(index) || index<0 || index>=3
            || !Number.isSafeInteger(position) || !Number.isSafeInteger(duration)
            || position<0 || position>=duration) return null;
    const old=rows.find(row=>row.key===key);
    if (!old && rows.length>=capacity) return null;
    const next=slots(rows,key).slice();next[index]=position;
    const entry=Object.freeze({key,slots:Object.freeze(next)});
    return Object.freeze(old ? rows.map(row=>row===old ? entry : row) : rows.concat([entry]));
}


// Import only a complete, already verified exact saved record; the caller
// commits it after Desktop forget has been confirmed. No lease is restored.
function restore(rows,key,positions) {
    if (!key || !Array.isArray(positions) || positions.length!==3
            || !positions.every(ms=>Number.isSafeInteger(ms)&&ms>=-1)) return null;
    const old=rows.find(row=>row.key===key);
    if (!old && rows.length>=capacity) return null;
    const entry=Object.freeze({key,slots:Object.freeze(positions.slice())});
    return Object.freeze(old ? rows.map(row=>row===old?entry:row) : rows.concat([entry]));
}
