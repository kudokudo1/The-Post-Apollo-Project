.import "../components/Px7EncodedDisc.js" as Encoded
.import "../components/MediaFormatArtwork.js" as Formats

// Presentation only. Use the exact admitted writer receipt; never infer an
// actual write from the stock label or grant playback/transfer authority.
function metadata(disc) {
    if (["px7-data-cdr-recorded","px7-mini-cdr-recorded"].includes(disc?.kind)) {
        if (!Encoded.isFilled(disc) || typeof disc.path!=="string" || !disc.path.startsWith("/")) return null;
        try {if (decodeURIComponent(disc.ref.slice(7))!==disc.path) return null;} catch (_) {return null;}
        // hifi_record_take.take_identity: dev, inode, exact st_size, mtime, ctime.
        // This is the already verified capture receipt, not a filesystem read.
        const bytes=Number(disc.fileIdentity.split(":")[2]), mini=disc.kind==="px7-mini-cdr-recorded";
        const name=disc.path.split("/").pop();
        if (!name) return null;
        return {name,bytes:Number.isSafeInteger(bytes)&&bytes>44?bytes:-1,
            art:mini?"mini-cdr-written.svg":"data-cdr-written.svg",
            windows:mini?{view:[23.5,23.5,81,81],name:[34,82.8,60,7.2],metadata:[41,91.2,46,4.5],ink:"#303D3D"}
                :{view:[3.5,3.5,121,121],name:[25,34,78,10],metadata:[32,94,64,7],ink:"#2D533E"}};
    }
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
    return {name:disc.name.split("/").pop(),bytes:r.bytes,art:"data-cdr-written.svg",
        windows:{view:[3.5,3.5,121,121],name:[25,34,78,10],metadata:[32,94,64,7],ink:"#2D533E"}};
}


// Same print windows and metadata as the QML face. The existing legacy
// PX7 Canvas retains its projected spindle, art, rotation and layer order.
function paintCanvas(ctx,disc,diameter) {
    const m=metadata(disc);
    if (!m || diameter<55) return;
    const windows=m.windows, v=windows.view, scale=diameter/v[2];
    ctx.save();ctx.fillStyle=windows.ink;ctx.textAlign="center";ctx.textBaseline="middle";
    const units=Formats.fileSizeLabel(m.bytes), lines=[
        {rect:windows.name,text:m.name,bold:true},
        {rect:windows.metadata,text:"WAV"+(units?" / "+units:""),bold:false}
    ];
    for (const line of lines) {
        const [x,y,w,h]=line.rect, max=Math.max(0,w*scale-2);
        ctx.font=(line.bold?"bold ":"")+Math.max(1,Math.min(15,Math.floor(h*scale*.9)))+"px sans-serif";
        let text=line.text;
        if (ctx.measureText(text).width>max) {
            const chars=Array.from(text);let left=Math.ceil(chars.length/2),right=left;
            do {
                if (left>=chars.length-right) left=Math.max(0,left-1); else right=Math.min(chars.length,right+1);
                text=chars.slice(0,left).join("")+"…"+chars.slice(right).join("");
            } while ((left>0||right<chars.length)&&ctx.measureText(text).width>max);
        }
        ctx.fillText(text,(x-v[0]+w/2)*scale-diameter/2,(y-v[1]+h/2)*scale-diameter/2);
    }
    ctx.restore();
}
