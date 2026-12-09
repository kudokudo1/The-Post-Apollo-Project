// Bounded, one-pass READ session. No persistent cache or retry.
.pragma library
function references(segments) {
    if (!Array.isArray(segments)) return [];
    const refs=[];
    for (const row of segments) {
        if (row.kind!=="attachment") continue;
        if (typeof row.ref!=="string" || !/^asset:[0-9a-f]{64}\.(png|svg)$/.test(row.ref)) return [];
        if (!refs.includes(row.ref)) refs.push(row.ref);
        if (refs.length>32) return [];
    }
    return refs;
}
function receiptMatches(ref,receipt) {
    return receipt && receipt.ref===ref && Number.isInteger(receipt.bytes) &&
        receipt.bytes>0 && receipt.bytes<=2097152 && typeof receipt.base64==="string" &&
        receipt.base64.length===4*Math.ceil(receipt.bytes/3) &&
        /^[A-Za-z0-9+/]+={0,2}$/.test(receipt.base64) &&
        (receipt.base64.endsWith("==")?2:receipt.base64.endsWith("=")?1:0)===(3-receipt.bytes%3)%3;
}
