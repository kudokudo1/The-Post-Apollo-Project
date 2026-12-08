// Read-only interpretation of owner-reported lifecycle, not process liveness.
// IDLE does not establish health; FAILED reports a failed request, not a diagnosis.
function voiceObservation(state, busy) {
    if (typeof busy !== "boolean" || ["IDLE","STARTING","SPEAKING","STOPPING","FAILED"].indexOf(state) < 0)
        return null;
    const expectedBusy = state === "STARTING" || state === "SPEAKING" || state === "STOPPING";
    if (busy !== expectedBusy) return null;
    return {
        instance: "OWNER CONNECTED",
        activity: state,
        health: state === "FAILED" ? "REQUEST FAILED" : "UNKNOWN"
    };
}
// Scalar observations only. Collection admission is not proof of execution.
// Telemetry refers only to KillStore's exposed primary sampler, not its detail sampler.
function sharedObservation(id, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting) {
    const valid = values => values.every(value => typeof value === "boolean");
    const row = (activity, health, instance) => ({
        instance: instance || "OWNER CONNECTED", activity, health: health || "UNKNOWN"
    });
    if (id === "kill-store" && valid([enabled]))
        return row(enabled ? "COLLECTION ENABLED" : "COLLECTION DISABLED");
    if (id === "process-telemetry" && valid([snapshot, mini]))
        return row(snapshot && mini ? "SNAPSHOT + MINI LOADING" : snapshot ? "SNAPSHOT LOADING" : mini ? "MINI LOADING" : "NO PRIMARY LOAD REPORTED",
                   "UNKNOWN", "PRIMARY SAMPLER ONLY");
    if (id === "cpuplus-diagnostics" && valid([diagnostic, fault, archive, workflow])) {
        const active = [];
        if (diagnostic) active.push("CAPTURE BUSY");
        if (archive) active.push("ARCHIVE BUSY");
        if (workflow) active.push("WORKFLOW CATALOG BUSY");
        return row(active.length ? active.join(" + ") : "NO BUSY FLAG REPORTED",
                   fault ? "OWNER REPORTS FAULT" : "UNKNOWN");
    }
    if (id === "memory-operation" && valid([memory, waiting]) && (!waiting || memory))
        return row(waiting ? "WAITING FOR AUTH AGENT" : memory ? "OPERATION BUSY" : "IDLE");
    return null;
}
function describe(id, state, busy, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting) {
    const row = id === "hyper-voice" ? voiceObservation(state, busy)
        : sharedObservation(id, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting);
    return row ? "INSTANCE // " + row.instance + "\nACTIVITY // " + row.activity + "\nHEALTH // " + row.health
        : "INSTANCE / ACTIVITY / HEALTH // UNKNOWN";
}
