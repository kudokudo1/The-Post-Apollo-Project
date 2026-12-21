.pragma library

function speakerReadback(previous, observed) {
    // Folding may unload the observing face. That isn't an output change.
    // The running worker still verifies real ownership and sink presence.
    return observed || previous;
}

function key(source, speaker) {
    if (!source || !speaker) return "";
    return JSON.stringify([source,speaker]);
}

function next(attempt, wanted, inFlight) {
    if ((inFlight || !wanted) || attempt === wanted) return "";
    return wanted;
}

function usable(wanted, inFlight, workerReady) {
    return !!wanted && wanted === inFlight && workerReady;
}
