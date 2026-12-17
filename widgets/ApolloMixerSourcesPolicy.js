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
