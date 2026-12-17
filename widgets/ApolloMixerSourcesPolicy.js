// Only call reconcile with app identities verified against playback nodes.
// A live count means connected, not audible: paused nodes may still exist.
function clean(value) {
    return typeof value === "string" ? value.trim() : ""
}

function modeOf(value) {
    return value === "pin" || value === "hide" ? value : "auto"
}

function stored(value) {
    if (typeof value === "string") {
        try { value = JSON.parse(value) }
        catch (_) { return [] }
    }
    if (!Array.isArray(value)) return []
    const seen = new Set()
    const result = []
    for (const item of value) {
        if (!item || typeof item !== "object") continue
        const key = clean(item.key)
        const label = clean(item.label)
        if (!key || !label || seen.has(key)) continue
        seen.add(key)
        result.push({ key, label, icon: clean(item.icon), mode: modeOf(item.mode) })
    }
    return result
}

function observedMap(observed) {
    const current = new Map()
    if (!Array.isArray(observed)) return current
    for (const item of observed) {
        if (!item || typeof item !== "object") continue
        const key = clean(item.key)
        const label = clean(item.label)
        const count = item.liveCount
        if (!key || !label || !Number.isSafeInteger(count) || count < 1) continue
        if (!current.has(key))
            current.set(key, { key, label, icon: clean(item.icon), liveCount: count })
    }
    return current
}

function reconcile(state, observed) {
    const previous = new Map(stored(state).map(item => [item.key, item]))
    for (const [key, item] of observedMap(observed)) {
        const existing = previous.get(key)
        previous.set(key, { key, label: item.label, icon: item.icon || (existing ? existing.icon : ""),
                            mode: existing ? existing.mode : "auto" })
    }
    return Array.from(previous.values())
}

function rows(state, observed) {
    const current = observedMap(observed)
    return reconcile(state, observed).map(item => ({
        key: item.key, label: item.label, icon: item.icon, mode: item.mode,
        liveCount: current.has(item.key) ? current.get(item.key).liveCount : 0
    })).sort((a, b) => a.label.localeCompare(b.label) || a.key.localeCompare(b.key))
}

function setMode(state, key, mode) {
    const entries = stored(state)
    if (mode !== "auto" && mode !== "pin" && mode !== "hide") return entries
    return entries.map(item => item.key === key
                       ? { key: item.key, label: item.label, icon: item.icon, mode }
                       : item)
}

function modeFor(state, key) {
    const match = stored(state).find(item => item.key === key)
    return match ? match.mode : "auto"
}

function inventory(nodes, players, sinkType, sourceType, defaultSink, defaultSource) {
    const output = [], input = [], sessions = [];
    for (const node of nodes || []) {
        if (!node || node.isStream || (node.type !== sinkType && node.type !== sourceType))
            continue;
        const props = node.properties || {};
        const name = String(props["node.name"] || node.name || "");
        const monitor = props["device.class"] === "monitor" ||
            /(?:^|[._-])(?:monitor|loopback)(?:$|[._-])/i.test(name) ||
            /\/Monitor$/i.test(String(props["media.class"] || ""));
        const virtual = props["node.virtual"] === true || props["node.virtual"] === "true";
        const isOutput = node.type === sinkType;
        const label = String(props["node.description"] || node.description ||
            props["node.nick"] || node.nickname || name || (isOutput ? "Output device" : "Input device"));
        const isDefault = node === (isOutput ? defaultSink : defaultSource);
        const kind = monitor ? "LOOPBACK" : isOutput ? "OUTPUT" : "INPUT";
        (isOutput ? output : input).push({
            kind, label, detail: (isDefault ? "Default" : "Available") +
                (virtual && !monitor ? " · Virtual" : "")
        });
    }
    const seen = new Set();
    for (const player of players || []) {
        const bus = player && typeof player.dbusName === "string" ? player.dbusName : "";
        if (!bus.startsWith("org.mpris.MediaPlayer2.") ||
                bus.startsWith("org.mpris.MediaPlayer2.playerctld") || seen.has(bus))
            continue;
        seen.add(bus);
        sessions.push({ kind: "PLAYER", label: String(player.identity || player.desktopEntry ||
            bus.slice("org.mpris.MediaPlayer2.".length)), detail: "Registered · stream not assumed" });
    }
    const sorted = list => list.sort((a,b) => a.label.localeCompare(b.label));
    return sorted(output).concat(sorted(input), sorted(sessions));
}
