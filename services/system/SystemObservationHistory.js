// Isolated SYSTEM flight-recorder storage pilot. Reuse G4 numeric rings.
// No acquisition, timer, disk writes, runtime import or production defaults.
.import "CircularHistory.js" as Ring

// Fixed schema; no arbitrary keys, process identities, paths or payloads.
// -1 is a private unavailable sentinel, decoded to null at the read boundary.
var metrics = ["cpuPercent", "memoryPercent", "swapPercent", "rootStoragePercent",
               "collectorCpuMs", "collectorWallMs"];
// Explicit baseline profile; legacy SYSTEM banks retain their original schema.
var baselineMetrics = ["taskCreationsPerSecond", "availableBytes", "swapActive",
    "cpuSomePercent", "memorySomePercent", "memoryFullPercent",
    "ioSomePercent", "ioFullPercent"];
var states = ["WATCH", "FOCUS", "ALERT"];
var outcomes = ["success", "failure", "timeout", "unavailable"];
var columns = ["sequence", "atMs", "gapBefore", "outcome", "mode"].concat(metrics);

function create(capacity, maxGapMs, profile) {
    if (profile !== undefined && profile !== "baseline")
        throw new RangeError("Invalid recorder profile");
    if (!Number.isInteger(capacity) || capacity < 1 || capacity > 4096
            || !Number.isFinite(maxGapMs) || maxGapMs <= 0)
        throw new RangeError("Invalid recorder configuration");
    const rings = Object.create(null);
    const keys = profile === "baseline" ? columns.concat(baselineMetrics) : columns;
    for (const key of keys) rings[key] = Ring.create(capacity);
    return {capacity:capacity, maxGapMs:maxGapMs, rings:rings,
            lastSequence:null, lastAtMs:null, profile:profile || "system"};
}

function validMetric(key, value) {
    return typeof value === "number" && Number.isFinite(value) && value >= 0
        && (!key.endsWith("Percent") || value <= 100)
        && (key !== "swapActive" || value === 0 || value === 1);
}

// Sequence is issued by the owner; atMs must be on one monotonic clock
// for this bank. A new clock/session requires a new bank.
function append(bank, observation) {
    if (!bank || !observation || !Number.isSafeInteger(observation.sequence)
            || observation.sequence < 0 || !Number.isFinite(observation.atMs)
            || observation.atMs < 0
            || (bank.lastSequence !== null && observation.sequence <= bank.lastSequence)
            || (bank.lastAtMs !== null && observation.atMs <= bank.lastAtMs))
        return false;
    const outcome = outcomes.indexOf(observation.outcome);
    if (outcome < 0) return false;
    const gap = bank.lastSequence !== null &&
        (observation.sequence - bank.lastSequence !== 1
         || observation.atMs - bank.lastAtMs > bank.maxGapMs);
    const mode = states.indexOf(observation.mode);
    const values = observation.values || {};
    // Complete validation precedes any write. Only fixed scalar fields retained.
    Ring.append(bank.rings.sequence, observation.sequence);
    Ring.append(bank.rings.atMs, observation.atMs);
    Ring.append(bank.rings.gapBefore, gap ? 1 : 0);
    Ring.append(bank.rings.outcome, outcome);
    Ring.append(bank.rings.mode, mode);
    for (const key of bank.profile === "baseline" ? metrics.concat(baselineMetrics) : metrics) {
        const value = values[key];
        const cost = key === "collectorCpuMs" || key === "collectorWallMs";
        Ring.append(bank.rings[key], (cost || outcome === 0) && validMetric(key,value) ? value : -1);
    }
    bank.lastSequence = observation.sequence;
    bank.lastAtMs = observation.atMs;
    return true;
}

// Copy only on explicit read, with a globally fixed number of columns.
function snapshot(bank) {
    const result = [];
    if (!bank) return result;
    const ring = bank.rings.sequence;
    function get(key,i) {
        const r = bank.rings[key];
        return r.slots[(r.start+i)%r.capacity];
    }
    for (let i=0;i<ring.size;i++) {
        const values = {};
        for (const key of bank.profile === "baseline" ? metrics.concat(baselineMetrics) : metrics) {
            const value = get(key,i);
            values[key] = value < 0 ? null : value;
        }
        result.push({sequence:get("sequence",i),atMs:get("atMs",i),
            gapBefore:!!get("gapBefore",i),outcome:outcomes[get("outcome",i)],
            mode:states[get("mode",i)] || null,values:values});
    }
    return result;
}

// One selected-source channel in the same owner bank. It cannot retain an
// inventory, process records or paths. Changing selection drops old values.
function validTrend(kind,id) {
    if (typeof id !== "string" || id.length > 160 || !id || /[\x00-\x1f\x7f]/.test(id)) return false;
    return (kind==="temperature" && id.startsWith("thermal:"))
        || (kind==="fan" && id.startsWith("fan:"))
        || (kind==="gpu" && id.startsWith("system:gpu:"))
        || (kind==="disk" && id.startsWith("system:disk:"))
        || (kind==="network" && id.startsWith("system:net:"));
}
function selectTrend(bank,kind,id) {
    if (!bank) return false;
    if (!validTrend(kind,id)) {
        if (!bank.trend) return false;
        bank.trend=null;
        return true;
    }
    if (bank.trend?.kind===kind && bank.trend?.id===id) return false;
    bank.trend={kind:kind,id:id,rows:[]};
    return true;
}
function selectedTrendValue(payload,trend) {
    if (!payload || !trend) return null;
    const rows=trend.kind==="temperature"?payload.thermal:trend.kind==="fan"?payload.fans:payload.system;
    if (!Array.isArray(rows)) return null;
    const exact=rows.filter(row=>row && row.id===trend.id);
    if (exact.length!==1) return null;
    const row=exact[0], valid = v=>typeof v==="number" && Number.isFinite(v);
    if (trend.kind==="temperature")
        return row.tempAvailable===true && valid(row.tempC) && row.tempC>=-273.15 && row.tempC<=1000 ? row.tempC : null;
    if (trend.kind==="fan")
        return row.rpmAvailable===true && row.rpmReadAvailable===true && valid(row.rpm) && row.rpm>=0 && row.rpm<=100000 ? row.rpm : null;
    if (trend.kind==="gpu")
        return valid(row.usage) && row.usage>=0 && row.usage<=100 ? row.usage : null;
    const a=trend.kind==="disk"?row.traceReadBps:row.traceRxBps;
    const b=trend.kind==="disk"?row.traceWriteBps:row.traceTxBps;
    return valid(a)&&valid(b)&&a>=0&&b>=0&&a+b<=1e15 ? a+b : null;
}
function appendTrend(bank,payload) {
    if (!bank?.trend || !Number.isSafeInteger(bank.lastSequence) || !Number.isFinite(bank.lastAtMs)) return;
    const trend=bank.trend, rows=trend.rows, previous=rows[rows.length-1];
    const row={sequence:bank.lastSequence,atMs:bank.lastAtMs,
        gapBefore:!!previous&&(bank.lastSequence!==previous.sequence+1||bank.lastAtMs-previous.atMs>bank.maxGapMs),
        outcome:"success",value:selectedTrendValue(payload,trend)};
    if (rows.length>=bank.capacity) rows.shift();
    rows.push(row);
}
function trendSnapshot(bank,kind,id) {
    const trend=bank?.trend;
    return trend&&trend.kind===kind&&trend.id===id ? trend.rows.map(row=>Object.assign({},row)) : [];
}
