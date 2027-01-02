// Shared file-art lookup: file extension is an artwork convention, not a decoder.
function extension(name) {
    const m = String(name || "").toLowerCase().match(/\.([a-z0-9]+)$/);
    return m ? m[1] : "";
}
function formatFor(name) {
    switch (extension(name)) {
    case "mp3": return "mp3";
    case "flac": return "flac";
    case "wav": return "wav";
    case "ogg": case "oga": return "ogg";
    case "mp4": case "m4v": return "mp4";
    case "mkv": case "m2ts": return "bluray";
    case "aac": return "aac";
    case "m4a": return "m4a"; // container only; no AAC artwork without typed proof
    case "opus": return "opus";
    default: return "";
    }
}
function artworkName(format) {
    if (["mp3","flac","wav","ogg","mp4","bluray"].includes(format)) return format + "-apollo-disc";
    if (format === "aac") return "aac-apollo-dataplay-orange";
    if (format === "opus") return "opus-apollo-record";
    return "";
}
// The checked-in mini artwork inventory is independent of format support.
function hasMiniArtwork(name) {
    return ["mp3-apollo-disc","flac-apollo-disc","wav-apollo-disc","ogg-apollo-disc",
            "mp4-apollo-disc","bluray-apollo-disc","aac-apollo-minidisc","opus-apollo-record",
            "aac-apollo-dataplay-orange","aac-apollo-dataplay-cyan","aac-apollo-dataplay-magenta"].includes(name);
}

// Unsigned-looking media art isn't a valid file type authority. Only
// regular, non-executable rows from the existing local listing get art.
function supportedLocalMediaFormat(row) {
    const bits = String(row?.permissions ?? "");
    if (row?._fileRecord !== true || row.kind !== "f" || row.isDir || row.isParent
            || bits.length < 10 || /[xst]/.test(bits[3]+bits[6]+bits[9])) return "";
    return formatFor(row.name);
}
function spindleKind(format) {
    switch (format) {
    case "wav": return "mini-cd";
    case "mp3": case "flac": case "ogg": return "cd";
    case "mp4": return "dvd";
    case "bluray": return "blu-ray";
    default: return "";
    }
}
function audioSeatAllowed(name) {
    return ["mp3","flac","wav","ogg","oga"].includes(extension(name));
}

// Presentation only: unknown size stays unprinted; media access stays with the caller.
function fileSizeLabel(bytes) {
    if (typeof bytes !== "number" || !Number.isSafeInteger(bytes) || bytes < 0) return "";
    const units = ["B", "KB", "MB", "GB", "TB", "PB"];
    let step = 0;
    let scaled = bytes;
    while (scaled >= 999.95 && step < units.length - 1) {
        scaled /= 1000;
        step++;
    }
    return Number(scaled.toFixed(step ? 1 : 0)) + " " + units[step];
}

// The printed number belongs to the recorded object, never the receiving slot.
function takePrintLabel(number) {
    return "Take " + String(number).padStart(2,"0");
}


// Mechanical media types; custody and source authorization stay with the owner.
function isBlankDiscKind(kind) {
    return kind === "mini-cdr" || kind === "data-cdr" || kind === "voice-o-graph"
}

// SVG print windows, not decoder or playback policy. Preserve the existing
// material rim/hub: the face uses an annulus, vinyl only the inner label.
function discCoverMask(format, detailed) {
    if (format === "opus")
        return {origin:0, view:300, cx:150, cy:148, outer:69.7, hx:150, hy:151, inner:9.35};
    if (format === "wav")
        return {origin:detailed ? 23.5 : 3.5, view:detailed ? 81 : 121,
                cx:64, cy:64, outer:37.8, hx:64, hy:64, inner:11.15};
    if (["mp3","flac","ogg","mp4","bluray"].includes(format))
        return {origin:3.5, view:121, cx:64, cy:64, outer:format === "ogg" ? 56.4 : 57.7,
                hx:64, hy:64, inner:11.15};
    return null; // DataPlay/MiniDisc have their own inner shell paint.
}

function coverPngUrl(encoded) {
    if (typeof encoded !== "string" || encoded.length < 32 || encoded.length > 262144
            || encoded.length % 4 !== 0 || !/^iVBORw0KGgo[A-Za-z0-9+/]*={0,2}$/.test(encoded))
        return "";
    return "data:image/png;base64," + encoded;
}

// Opt-in carrier-gallery printing. Rectangles are in the actual detailed
// SVG viewBox coordinates: existing ruled title areas, paper labels or
// spare annulus surfaces, never the spindle hole or surrounding tile.
function galleryPrintWindows(format) {
    const disc = (name, metadata, ink) =>
        ({ view:[3.5,3.5,121,121], name, metadata, ink });
    switch (format) {
    case "mp3": {
        // Gold MP3 CD-R: three actual upper rules, centre first, then
        // lower, then upper. Its lower annulus still carries size/format.
        const gold=disc([29,30,70,9],[31,87,66,7],"#4B3D23");
        gold.nameRules=[[29,39,70],[20,46,88],[39,32,50]];
        return gold;
    }
    case "flac": return disc([26,26.4,76,8.6],[26,84,76,9],"#263D3C");
    case "ogg": return disc([25,33.5,78,10],[30,94,68,7],"#2D533E");
    case "mp4": return disc([24,20,80,19],[25,87,78,13],"#56415E");
    case "bluray": return disc([25,34,78,12],[25,78,78,11],"#DCF3FA");
    case "wav": return {view:[23.5,23.5,81,81],name:[39,82.5,50,8],
        metadata:[45,97,38,5],ink:"#303D3D"};
    // The DataPlay v9 asset has an explicit paper/track-title/file-size
    // area on its actual disc. Use the same title and size baseline region.
    case "aac": return {view:[0,0,42.2,33.5],name:[11,4.0,17,2.45],
        metadata:[7.9,6.55,23.0,2.25],ink:"#23212B"};
    // The record has a small paper label. Use the empty areas below the
    // existing date/address form and above the lower ruled caption;
    // never falsely populate DATE/FROM/TO or cover the original grooves.
    case "opus": return {view:[0,0,300,300],name:[99,125.5,102,10],
        metadata:[110,191,80,8],ink:"#9A4433"};
    default: return null;
    }
}

// Actual detailed stock SVG geometry. The one-unit offset shadow of these
// square viewboxes extends past the source raster's bottom by .85 units.
// Gallery presentation reconstructs that existing exposed rim below it.
function galleryDiscRim(format) {
    if(format==="wav")return {view:81,radius:40,depth:1,stroke:.7};
    if(["mp3","flac","ogg","mp4","bluray"].includes(format))
        return {view:121,radius:60,depth:1,stroke:.7};
    return null;
}


// Exact source-backed carrier print. A catalog receipt may know only its
// filename; unknown bytes remain unknown rather than becoming blank stock.
function carrierFilePrint(receipt) {
    if (!receipt || !["library","shelf-file","dvd"].includes(receipt.kind)
            || typeof receipt.name!=="string" || !receipt.name) return null;
    const name=receipt.name.split("/").pop();
    if (!name) return null;
    const size=[receipt.fileSizeBytes,receipt.shelfSource?.bytes,receipt.shelfFile?.bytes,
        receipt.video?.fileSizeBytes].find(value=>Number.isSafeInteger(value)&&value>=0);
    return {name,format:formatFor(name),bytes:size===undefined?-1:size};
}
