// G4b2 candidate: one bank for a complete admitted mini measurement batch.
// No acquisition, QML signals or renderer ownership. Only caller-owned bank
// is mutable. Read APIs return ordinary independent chronological arrays.
.import "CircularHistory.js" as Ring

var metrics = ["cpu", "mem", "io", "age", "combined"];

function create(capacity) {
    // Validate capacity even before the first process appears.
    if (!Number.isInteger(capacity) || capacity < 1 || capacity > 65536)
        throw new RangeError("Invalid history capacity");
    return { capacity: capacity, processes: Object.create(null),
             favorites: Object.create(null), lastSequence: -1 };
}

function exactKey(row) {
    if (!row || !Number.isSafeInteger(row.pid) || row.pid <= 0
            || !Number.isSafeInteger(row.startTicks) || row.startTicks <= 0)
        return "";
    return row.pid + ":" + row.startTicks;
}

function identity(row) {
    // Match the existing persistent identity policy, not process identity.
    const comm = String(row.comm || row.name || row.label || "").trim();
    if (comm) return comm.toLowerCase();
    const args = String(row.args || "").trim();
    const first = args.split(/\s+/)[0] || "";
    const parts = first.split("/");
    return String(parts[parts.length - 1] || first).toLowerCase();
}

function finite(value) {
    return typeof value === "number" && Number.isFinite(value) && value >= 0;
}

function write(bank, record, metric, value) {
    // A missing observation breaks the contiguous series. Never insert a
    // synthetic zero or skip a hole while pretending timestamps align.
    if (!finite(value)) {
        if (record[metric]) Ring.clear(record[metric]);
        return;
    }
    if (!record[metric]) record[metric] = Ring.create(bank.capacity);
    Ring.append(record[metric], value);
}

function appendBatch(bank, liveRows, samples, selectedRows, sequence) {
    // Producer sequence belongs to the authoritative acquisition lifecycle.
    // An old or duplicate delivery cannot roll back live membership or traces.
    if (!Number.isSafeInteger(sequence) || sequence < 0
            || sequence <= bank.lastSequence
            || !Array.isArray(liveRows) || !Array.isArray(samples)
            || !Array.isArray(selectedRows)) return false;
    bank.lastSequence = sequence;
    const live = Object.create(null);
    const pidKeys = Object.create(null);
    const ambiguous = Object.create(null);
    for (const row of liveRows) {
        const key = exactKey(row);
        if (!key) continue;
        if (pidKeys[row.pid] && pidKeys[row.pid] !== key)
            ambiguous[row.pid] = true;
        pidKeys[row.pid] = key;
        live[key] = row;
    }

    const selected = Object.create(null);
    for (const row of selectedRows || []) {
        const key = exactKey(row);
        if (key) selected[key] = true;
    }
    const accepted = Object.create(null);
    const duplicate = Object.create(null);
    for (const sample of samples) {
        const key = exactKey(sample);
        if (!key || !live[key] || ambiguous[sample.pid]) continue;
        if (accepted[key]) duplicate[key] = true;
        accepted[key] = sample;
    }
    const favoriteValues = Object.create(null);
    for (const key of Object.keys(live)) {
        const row = live[key];
        if (ambiguous[row.pid]) continue;
        const sample = duplicate[key] ? null : accepted[key];
        const id = identity(row);
        // A process absent from this batch cannot extend a continuous trace.
        const record = bank.processes[key] || (bank.processes[key] = Object.create(null));
        if (record.discontinuous) {
            for (const metric of metrics.concat(["miniCpu"]))
                if (record[metric]) Ring.clear(record[metric]);
            record.discontinuous = false;
        }
        const values = sample && sample.values;
        const cpu = values && finite(values.cpu) ? values.cpu : null;
        for (const metric of metrics)
            write(bank, record, metric, values ? values[metric] : null);
        write(bank, record, "miniCpu", cpu === null ? null : Math.min(100, cpu));
        if (id && cpu !== null) {
            const clamped = Math.min(100, cpu);
            if (favoriteValues[id] === undefined || clamped > favoriteValues[id])
                favoriteValues[id] = clamped;
        }
    }

    // Live rows plus explicitly selected exact identities are the only
    // retained process keys. A retained exited selection is read-only.
    for (const key of Object.keys(bank.processes)) {
        const row = live[key];
        if (!row || ambiguous[row.pid]) {
            if (!selected[key]) delete bank.processes[key];
            else bank.processes[key].discontinuous = true;
        }
    }
    // Favorite histories retain the existing max-CPU-per-identity policy.
    // They are a distinct aggregate, never a substitute for an exact PID read.
    for (const id of Object.keys(bank.favorites))
        if (favoriteValues[id] === undefined) delete bank.favorites[id];
    for (const id of Object.keys(favoriteValues)) {
        if (!bank.favorites[id]) bank.favorites[id] = Ring.create(bank.capacity);
        Ring.append(bank.favorites[id], favoriteValues[id]);
    }
    return true;
}

function readProcess(bank, row, metric) {
    const key = exactKey(row);
    const record = key && bank.processes[key];
    const ring = record && record[metric];
    return ring && (metric === "miniCpu" || metrics.indexOf(metric) !== -1)
           ? Ring.snapshot(ring) : [];
}

// Ranking needs two scalars, not a copied chronological frame.
// The last sixteen values are counted by logical ring index after wrap.
function cpuStats(bank, row) {
    const key = exactKey(row);
    const record = key && bank.processes[key];
    const ring = record && record.miniCpu;
    if (!ring || !ring.size) return null;
    let peak = 0;
    let total = 0;
    const tail = Math.max(0, ring.size - 16);
    for (let i = 0; i < ring.size; i++) {
        const value = ring.slots[(ring.start + i) % ring.capacity];
        peak = Math.max(peak, value);
        if (i >= tail) total += value;
    }
    return {peak: peak, average: total / (ring.size - tail)};
}

function readFavorite(bank, id) {
    const normalized = String(id || "").trim().toLowerCase();
    const ring = bank.favorites[normalized];
    return ring ? Ring.snapshot(ring) : [];
}

function readCombi(bank, row) {
    // Contiguous tail alignment is valid because each live identity gets
    // exactly one observation or an explicit gap per admitted batch.
    const keys = ["cpu", "mem", "io", "age"];
    const values = keys.map(key => readProcess(bank, row, key));
    const count = Math.min.apply(null, values.map(series => series.length));
    const result = Object.create(null);
    for (let i = 0; i < keys.length; i++)
        result[keys[i]] = count ? values[i].slice(-count) : [];
    return result;
}
