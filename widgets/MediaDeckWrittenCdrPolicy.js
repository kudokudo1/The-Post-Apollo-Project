// Presentation only. Use the exact admitted writer receipt; never infer an
// actual write from the stock label or grant playback/transfer authority.
function metadata(disc) {
    const r=disc?.writtenReceipt;
    if (disc?.kind!=="px9-data-cdr-written" || !r || r.kind!==disc.kind
            || r.blank?.stock_id!=="stock:data-cdr" || !/^[a-f0-9]{32}$/.test(r.blank?.instance??"")
            || typeof r.uri!=="string" || !r.uri.startsWith("file:///")
            || !r.uri.endsWith("/"+r.blank.instance+".data-cdr.wav")
            || r.uri!==disc.ref || r.file_identity!==disc.identity
            || !/^[0-9]+(?::[0-9]+){4}$/.test(r.source_identity??"")
            || !/^[0-9]+(?::[0-9]+){4}$/.test(r.file_identity??"")
            || !/^[a-f0-9]{64}$/.test(r.sha256??"")
            || r.format!=="wav" || r.codec!=="pcm_s16le" || !Number.isSafeInteger(r.bytes) || r.bytes<=44
            || typeof disc.name!=="string" || !/\.wav$/i.test(disc.name)) return null;
    return {name:disc.name.split("/").pop(),bytes:r.bytes,
        windows:{view:[3.5,3.5,121,121],name:[25,34,78,10],metadata:[32,94,64,7],ink:"#2D533E"}};
}
