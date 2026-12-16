.pragma library

// Presentation only: ps already provides a flattened command line. Do not
// search arbitrary arguments or read procfs again. Chromium child switches
// must lead the existing command text and agree with its recognized comm.
var browserNames = {
    brave: "Brave", "brave-browser": "Brave", chromium: "Chromium",
    "chromium-browser": "Chromium", chrome: "Chrome",
    "google-chrome": "Chrome", "google-chrome-stable": "Chrome",
    msedge: "Edge", "microsoft-edge": "Edge"
};
var childRoles = {
    renderer: "RENDERER", "gpu-process": "GPU", utility: "UTILITY", zygote: "ZYGOTE"
};
var utilityRoles = {
    "network.mojom.NetworkService": "NETWORK",
    "audio.mojom.AudioService": "AUDIO",
    "storage.mojom.StorageService": "STORAGE",
    "video_capture.mojom.VideoCaptureService": "VIDEO CAPTURE",
    "data_decoder.mojom.DataDecoderService": "DATA DECODER"
};
function lookup(values, key) {
    return Object.prototype.hasOwnProperty.call(values,key) ? values[key] : "";
}
function appName(row) {
    const value = typeof row.name === "string" && row.name.trim() ? row.name
        : typeof row.comm === "string" ? row.comm : "";
    const display = value.startsWith("/") ? value.slice(value.lastIndexOf("/") + 1) : value;
    const cleaned = display.slice(0,64).replace(/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/g,"?").trim();
    if (!cleaned) return "PROCESS";
    return lookup(browserNames,cleaned.toLowerCase()) || cleaned;
}
function knownRole(row) {
    const comm = typeof row.comm === "string" ? row.comm.toLowerCase() : "";
    const family = lookup(browserNames,comm);
    if (!family || typeof row.args !== "string" || row.censusLean) return "";
    const args = row.args.slice(0,768);
    if (/[\x00-\x1f\x7f]/.test(args)) return "";
    // Only inspect the executable and the very first switches. Ordinary
    // page/profile arguments, values containing a flag, and loose substrings
    // must never become evidence. A truncated token does not count as whole.
    const fields = /^\s*([^\s"'<>]+) +--type=([a-z-]+)(?= |$)(?: +--utility-sub-type=([\w.]+)(?= |$))?/.exec(args);
    if (!fields || (row.args.length > args.length && fields[0].length === args.length)) return "";
    if (/ +-{2}(?:type|utility-sub-type)=/.test(args.slice(fields[0].length))) return "";
    const exe = fields[1].slice(fields[1].lastIndexOf("/") + 1).toLowerCase();
    if (lookup(browserNames,exe) !== family) return "";
    const role = lookup(childRoles,fields[2]);
    if (fields[3] && fields[2] !== "utility") return "";
    return fields[2] === "utility" && fields[3] ? lookup(utilityRoles,fields[3]) || role : role;
}
function presentation(row, allowExistingArgs) {
    const source = row || {};
    const pid = Number.isSafeInteger(source.pid) && source.pid > 0 ? "PID " + source.pid : "PID ?";
    const role = allowExistingArgs ? knownRole(source) : "";
    const name = appName(source);
    return {label:name + " // " + (role || pid), secondary:role ? pid : ""};
}
