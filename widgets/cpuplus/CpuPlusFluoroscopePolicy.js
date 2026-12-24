.pragma library

// Presentation-only projection of already-authorized CPU++ owner observations.
function result(label, value, state, metric) {
    return {label:label, value:value || "", state:state || "unverified",
            evidence:state !== undefined && state !== "unverified", metric:metric || ""}
}
function knownNumber(value) {
    return typeof value === "number" && Number.isFinite(value) && value >= 0
}
function metricKey(id) {
    const keys={"system:cpu":"cpuPercent","system:memory":"memoryPercent",
                "system:swap":"swapPercent","system:rootfs":"rootStoragePercent"}
    return keys[id] || ""
}
function system(entry, fallback) {
    if (!entry) return result(fallback || "SYS")
    const tag=String(entry.category || fallback || "SYS").toUpperCase()
    const key=metricKey(entry.id)
    if (key && knownNumber(entry.usage) && entry.usage <= 100)
        return result(tag, Math.round(entry.usage*10)/10 + "%", "live", key)
    const text=String(entry.metric || entry.secondary || "").trim()
    if (!text || /N\/A|UNAVAILABLE|UNKNOWN|UNSET|WAITING/i.test(text))
        return result(tag)
    return result(tag,text,"live","")
}
function plan(mode, memory, count, entry, overviewCpu, thermalSubMode, systemSubMode, network) {
    if (memory) {
        const tag=memory.diagnosticSubject === "SWAP" ? "SWAP" : "MEM"
        const badge=String(memory.scanBadge || "")
        if (!badge || badge === "UNAVAILABLE") return result(tag)
        if (badge === "SCANNING" || badge === "RESCANNING")
            return result(tag,badge,"scanning")
        if (badge.startsWith("LIVE")) return result(tag,badge,"live",tag==="SWAP"?"swapPercent":"memoryPercent")
        return result(tag,badge,"stalled")
    }
    if (mode===0) return system(overviewCpu,"CPU")
    if (mode===1)
        return knownNumber(count) && Number.isInteger(count)
            ? result("KILL",String(count)+" SHOWN","live") : result("KILL")
    if (mode===2) {
        const fan=thermalSubMode===1
        if (!entry) return result(fan?"FAN":"TEMP")
        if (fan && entry.rpmAvailable !== false && knownNumber(entry.rpm))
            return result("FAN",Math.round(entry.rpm)+" RPM","live")
        if (!fan && typeof entry.tempC === "number" && Number.isFinite(entry.tempC))
            return result("TEMP",entry.tempC.toFixed(1)+"°C","live")
        return result(fan?"FAN":"TEMP")
    }
    if (mode===3) return system(entry,systemSubMode==="ALL"?"SYS":systemSubMode)
    // Existing CPU++ network badge applies to Favorites, ID and Settings.
    if (network && network.code === "online") return result("NET",network.label,"live")
    if (network && network.code === "limited") return result("NET",network.label,"stalled")
    if (network && network.code === "offline") return result("NET",network.label,"offline")
    return result("NET")
}
// Only real, contiguous successful measurements for one existing fixed metric.
// Never bridge gaps, nulls, failures, or invent waveform samples.
function percentTrace(rows, metric) {
    if (!Array.isArray(rows) || !["cpuPercent","memoryPercent","swapPercent","rootStoragePercent"].includes(metric)) return []
    const tail=[]
    for(let i=rows.length-1; i>=0 && tail.length<64; --i) {
        const row=rows[i]
        const value=row && row.values && row.values[metric]
        if (!row || row.outcome!=="success" || !knownNumber(value) || value>100) break
        tail.unshift(value)
        if (row.gapBefore) break
    }
    return tail.length<2 ? [] : tail.map((value,i)=>({
        x:25+i*110/(tail.length-1), y:57-value*27/100
    }))
}
