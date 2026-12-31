.pragma library
// Shared CPU++ SYSTEM rail identities. Color comes from Colors.resourceColor.
function glyph(category, drmKind) {
    switch(String(category||"").toUpperCase()) {
    case "CPU": return "";
    case "MEMORY": return "";
    case "GPU": return drmKind==="connector"?"󰍹":"󰢮";
    case "STORAGE": return "";
    case "NETWORK": return "🛰";
    case "SWAP": return "⇄";
    case "PSU": return "⚡";
    default: return "🖳";
    }
}
function categories() {
    return [["ALL","ALL"],["CPU","CPU"],["MEM","MEMORY"],["GPU","GPU"],
        ["DISK","STORAGE"],["NET","NETWORK"],["SWAP","SWAP"],["PSU","PSU"]]
        .map(v=>({name:v[0],key:v[1],symbol:glyph(v[1],"")}));
}
