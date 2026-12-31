.pragma library

// Only known exact desktop identities. No matching arbitrary titles, tooltips,
// notification summaries, commands or substrings.
function desktopId(value) {
    const id=String(value??"").trim().toLowerCase().replace(/\.desktop$/, "");
    return ["zoom","us.zoom.zoom","zoom-client"].includes(id);
}
function notificationSurface(entry,browserPolicy) {
    if (!entry) return "";
    if (desktopId(entry.sourceId)) return "native";
    if (!browserPolicy || !browserPolicy.chromiumFamily(entry.source,entry.sourceId))
        return "";
    const host=browserPolicy.hostnameFor(entry.websiteHost);
    return host==="zoom.us" || host.endsWith(".zoom.us") ? "web" : "";
}
