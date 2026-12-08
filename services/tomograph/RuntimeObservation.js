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
function describe(id, state, busy) {
    const row = id === "hyper-voice" ? voiceObservation(state, busy) : null;
    return row ? "INSTANCE // " + row.instance + "\nACTIVITY // " + row.activity + "\nHEALTH // " + row.health
        : "INSTANCE / ACTIVITY / HEALTH // UNKNOWN";
}
