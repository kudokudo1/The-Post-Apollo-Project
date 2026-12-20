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
    case "aac": case "m4a": return "aac";
    case "opus": return "opus";
    default: return "";
    }
}
function artworkName(format) {
    if (["mp3","flac","wav","ogg","mp4","bluray"].includes(format)) return format + "-apollo-disc";
    if (format === "aac") return "aac-apollo-minidisc";
    if (format === "opus") return "opus-apollo-record";
    return "";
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
