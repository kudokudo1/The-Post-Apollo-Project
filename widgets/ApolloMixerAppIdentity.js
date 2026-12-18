.pragma library

function desktopKey(raw) {
    const value = typeof raw === "string" ? raw.replace(/\.desktop$/, "") : "";
    return /^[A-Za-z0-9][A-Za-z0-9_.-]{0,199}$/.test(value) ? value : "";
}

function executable(raw) {
    if (typeof raw !== "string" || !/^(?:\/[A-Za-z0-9_.+@-]+)*\/?[A-Za-z0-9_.+@-]+$/.test(raw))
        return "";
    return raw;
}

function basename(path) { return path.split("/").pop(); }

function start(entry) {
    return entry && Array.isArray(entry.command) ? executable(entry.command[0]) : "";
}

function result(entry) {
    return {key: desktopKey(entry.id), label: String(entry.name || entry.id), icon: String(entry.icon || "")};
}

function resolve(props, entries) {
    props = props || {};
    entries = entries || [];
    const id = desktopKey(props["application.id"]);
    const binary = executable(props["application.process.binary"]);
    const safeFallback = {key: "", label: binary ? basename(binary) : "Playback stream", icon: ""};
    const candidates = [];
    for (let i = 0; i < entries.length; i++) {
        if (entries[i] && desktopKey(entries[i].id))
            candidates.push(entries[i]);
    }

    // Verified packaging pairs: binaries differ from their desktop entry's
    // wrapper. Require the installed entry and the matching launcher token.
    // No Chromium/app-name aliases, substring matches, or browser-tab inference.
    let packaged = null;
    if (binary === "ChatGPT" || binary === "/usr/lib/chatgpt/ChatGPT") {
        const found = candidates.filter(e => desktopKey(e.id) === "chatgpt"
            && ["chatgpt", "/usr/bin/chatgpt"].indexOf(start(e)) >= 0);
        if (found.length === 1) packaged = found[0];
    } else if (["brave", "brave-browser-stable", "/usr/lib/opt/brave.com/brave/brave",
                "/opt/brave.com/brave/brave", "/usr/bin/brave-browser-stable"].indexOf(binary) >= 0) {
        const found = candidates.filter(e => desktopKey(e.id) === "brave-browser"
            && start(e) === "/usr/bin/brave-browser-stable");
        if (found.length === 1) packaged = found[0];
    }
    const explicit = id ? candidates.filter(e => desktopKey(e.id) === id) : [];
    if (explicit.length > 1) return safeFallback;
    if (explicit.length === 1) {
        const entry = explicit[0];
        if (packaged && entry !== packaged) {
            // The packaged Brave alias is the same installed launcher, not a PWA.
            if (desktopKey(packaged.id) === "brave-browser" && id === "com.brave.Browser"
                    && start(entry) === start(packaged))
                return result(packaged);
            return safeFallback;
        }
        return result(entry);
    }
    if (packaged)
        return result(packaged);
    if (!binary)
        return safeFallback;
    const exact = candidates.filter(e => {
        const launch = start(e);
        return launch && (launch === binary
            || (!binary.startsWith("/") && basename(launch) === binary));
    });
    return exact.length === 1 ? result(exact[0]) : safeFallback;
}


// Display aliases only. The exact same nodes, serials and app identities still
// back routing and volume. Never infer ownership from a track or app title.
function dedicatedPlaybackLabel(props, fallbackNodeName) {
    const name = (props || {})["node.name"] || fallbackNodeName || "";
    switch (name) {
    case "mpd.post-apollo-hifi-radio-owned": return "Hi-Fi Radio";
    case "mpd.post-apollo-hifi-owned": return "Hi-Fi Library";
    case "mpd.post-apollo-weather-radio-owned": return "Weather Radio";
    default: return "";
    }
}
