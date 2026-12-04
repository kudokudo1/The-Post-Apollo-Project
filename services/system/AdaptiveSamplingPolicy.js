.pragma library

// Pure, unactivated pilot. All timing and thresholds are supplied by a
// qualified caller; no production defaults or additional collectors.
function validConfig(c) {
    if (!c || typeof c !== "object") return false;
    const keys = ["baselineMs", "focusMs", "alertMs", "raiseAt", "recoverBelow",
                  "raiseDwellMs", "recoverDwellMs", "minStateMs", "maxGapMs"];
    if (!keys.every(k => typeof c[k] === "number" && Number.isFinite(c[k]))) return false;
    return c.alertMs >= 1 && c.alertMs <= c.focusMs && c.focusMs <= c.baselineMs
        && c.recoverBelow >= 0 && c.recoverBelow < c.raiseAt
        && c.raiseAt <= 100 && c.raiseDwellMs > 0 && c.recoverDwellMs > 0
        && c.minStateMs > 0 && c.maxGapMs >= c.baselineMs;
}

function initial() {
    return {mode:"WATCH", sinceMs:null, lastMs:null, lastObservedMs:null,
            highSince:null, lowSince:null, anomaly:false, reason:"initial"};
}

// Input time is monotonic milliseconds, not wall clock. Observations may
// arrive later than demand updates, but duplicates/out-of-order data cannot
// accumulate evidence. Unknown or gapped data never proves recovery.
function transition(state, input, config) {
    if (!validConfig(config) || !state || !input
            || !Number.isFinite(input.nowMs) || input.nowMs < 0
            || (state.lastMs !== null && input.nowMs < state.lastMs))
        return null;
    const c = config, now = input.nowMs;
    const s = Object.assign({}, state);
    if (s.sinceMs === null) s.sinceMs = now;
    s.lastMs = now;
    if (s.lastObservedMs !== null && now - s.lastObservedMs > c.maxGapMs) {
        s.highSince = null;
        s.lowSince = null;
    }
    const obs = input.observation;
    if (obs && Number.isFinite(obs.atMs) && obs.atMs >= 0 && obs.atMs <= now
            && now - obs.atMs <= c.maxGapMs
            && (s.lastObservedMs === null || obs.atMs > s.lastObservedMs)) {
        if (s.lastObservedMs !== null && obs.atMs - s.lastObservedMs > c.maxGapMs) {
            s.highSince = null;
            s.lowSince = null;
        }
        s.lastObservedMs = obs.atMs;
        const value = obs.value;
        if (!Number.isFinite(value) || value < 0 || value > 100) {
            s.highSince = null;
            s.lowSince = null;
        } else if (value >= c.raiseAt) {
            s.lowSince = null;
            if (s.highSince === null) s.highSince = obs.atMs;
            if (obs.atMs - s.highSince >= c.raiseDwellMs) s.anomaly = true;
        } else if (value <= c.recoverBelow) {
            s.highSince = null;
            if (s.lowSince === null) s.lowSince = obs.atMs;
            if (obs.atMs - s.lowSince >= c.recoverDwellMs) s.anomaly = false;
        } else {
            s.highSince = null;
            s.lowSince = null;
        }
    }
    // A budget veto must be explicit. Unknown budget is fail-closed for
    // escalation. Shedding is immediate; re-escalation is dwell-limited.
    const allowed = input.budgetAllowsDetail === true;
    const desired = !allowed ? "WATCH" : s.anomaly ? "ALERT"
                    : input.detailDemand === true ? "FOCUS" : "WATCH";
    if (desired !== s.mode && (!allowed || now - s.sinceMs >= c.minStateMs)) {
        s.mode = desired;
        s.sinceMs = now;
    }
    s.reason = !allowed ? "budget" : s.mode !== desired ? "dwell"
               : s.mode === "ALERT" ? "sustained anomaly"
               : s.mode === "FOCUS" ? "consumer demand" : "baseline";
    return s;
}

function requestedInterval(state, config) {
    if (!validConfig(config) || !state) return null;
    if (state.mode === "WATCH") return config.baselineMs;
    if (state.mode === "FOCUS") return config.focusMs;
    if (state.mode === "ALERT") return config.alertMs;
    return null;
}
