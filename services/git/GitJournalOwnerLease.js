// In-process custody policy for the journal client. This does not grant
// operating-system storage access, launch a worker, or authorize a fallback.
function create() {
    return {
        owner: null,
        uncertain: false,
        reservation: null,
        active: Object.create(null)
    };
}

function claim(state, kind) {
    if (!state || state.owner || state.uncertain
            || (kind !== "INLINE" && kind !== "WORKER"))
        return null;
    // Object identity prevents stale bindings from reusing this session's token.
    const owner = Object.freeze({kind: kind});
    state.owner = owner;
    return owner;
}

function owns(state, owner) {
    return !!state && !!owner && state.owner === owner && !state.uncertain;
}

function reserveBegin(state, owner, repository) {
    if (!owns(state, owner))
        return {error: "JOURNAL OWNER IS NOT AVAILABLE"};
    if (state.reservation)
        return {error: "ORIGINAL JOURNAL BEGIN STILL PENDING"};
    if (!repository)
        return {error: "NO JOURNAL REPOSITORY"};

    for (const id of Object.keys(state.active)) {
        if (state.active[id] !== repository)
            return {error: "ANOTHER REPOSITORY HAS AN IN-FLIGHT JOURNAL OPERATION"};
    }

    const reservation = {repository: repository};
    state.reservation = reservation;
    return {reservation: reservation};
}

function finishBegin(state, owner, reservation, operationId) {
    if (!owns(state, owner) || !reservation || state.reservation !== reservation)
        return false;
    state.reservation = null;
    if (operationId)
        state.active[operationId] = reservation.repository;
    return true;
}

function finishTerminal(state, owner, operationId, acknowledged) {
    if (!owns(state, owner) || !acknowledged)
        return false;
    // Historical durable-session records need not have begun in this process.
    // Terminal saves still go through the one owner, even after review moved.
    if (Object.prototype.hasOwnProperty.call(state.active, operationId))
        delete state.active[operationId];
    return true;
}

function markUncertain(state, owner) {
    if (!owns(state, owner))
        return false;
    state.uncertain = true;
    return true;
}
