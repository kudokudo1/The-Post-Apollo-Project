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
