// Selection policy only. No process execution, discovery, setters or fallback
// to numeric PipeWire/Pulse IDs. Roles are assigned by a trusted graph reader;
// client-provided application.* properties are deliberately ignored here.

function serial(value) {
    if (typeof value === "number")
        return Number.isSafeInteger(value) && value > 0 ? String(value) : "";
    return typeof value === "string" && /^[1-9][0-9]{0,19}$/.test(value) &&
        (value.length < 20 || value <= "18446744073709551615") ? value : "";
}

function identity(snapshot) {
    const session = snapshot && snapshot.session;
    if (!snapshot || !snapshot.graphEpoch || !session ||
            !/^:[A-Za-z0-9_.-]+$/.test(session.uniqueOwner || "") ||
            typeof session.selection !== "string" || !session.selection)
        return null;
    return {
        graph: snapshot.graphEpoch, owner: session.uniqueOwner, selection: session.selection,
        pid: Number.isSafeInteger(session.pid) && session.pid > 0 ? session.pid : 0,
        start: serial(session.startTicks)
    };
}

function alive(snapshot) {
    const rows = snapshot && snapshot.nodes || [];
    return rows.filter(row => row && row.kind === "audio-out-stream" && row.node &&
        row.node.ready === true && row.node.audio && serial(row.serial) &&
        rows.filter(possible => possible && serial(possible.serial) === serial(row.serial)).length === 1);
}

function directRows(snapshot, captured) {
    if (!captured || !captured.pid || !captured.start || !snapshot.session.directAttribution)
        return [];
    // A second attributed stream with no bound view/serial is still ambiguity.
    // Do not obtain a spurious unique answer by dropping a not-yet-ready node.
    const matches = (snapshot.nodes || []).filter(row => row && row.kind === "audio-out-stream" &&
        row.client && row.client.direct === true && row.client.secPid === captured.pid &&
        serial(row.client.startTicks) === captured.start);
    return matches.length === 1 ? alive(snapshot).filter(row => row === matches[0]) : [];
}

function ticket(snapshot, row, mode) {
    const captured = identity(snapshot);
    if (!captured || !row)
        return null;
    return Object.freeze({
        mode, identity: Object.freeze(captured),
        serial: serial(row.serial), node: row.node, audio: row.node.audio
    });
}

function chooseExplicit(snapshot, node) {
    const rows = alive(snapshot).filter(row => row.node === node);
    return rows.length === 1 ? ticket(snapshot, rows[0], "EXPLICIT_STREAM") : null;
}

function chooseDirect(snapshot) {
    const rows = directRows(snapshot, identity(snapshot));
    return rows.length === 1 ? ticket(snapshot, rows[0], "VERIFIED_DIRECT") : null;
}

// An explicit audio-only selection has no D-Bus player or transport grant.
function chooseAudioOnly(snapshot, node) {
    if (!snapshot?.graphEpoch) return null;
    const rows = alive(snapshot).filter(row => row.node === node);
    if (rows.length !== 1) return null;
    const row = rows[0];
    return Object.freeze({mode: "AUDIO_ONLY", identity: Object.freeze({graph: snapshot.graphEpoch}),
        serial: serial(row.serial), node, audio: node.audio});
}

function revalidateAudioOnly(snapshot, pick) {
    if (!snapshot?.graphEpoch || pick?.mode !== "AUDIO_ONLY" || pick.identity?.graph !== snapshot.graphEpoch)
        return null;
    return alive(snapshot).find(row => row.node === pick.node && row.node.audio === pick.audio
                               && serial(row.serial) === pick.serial)?.node ?? null;
}

function revalidate(snapshot, pick) {
    const current = identity(snapshot);
    if (!current || !pick || !pick.identity ||
            Object.keys(current).some(key => current[key] !== pick.identity[key]))
        return null;
    const eligible = pick.mode === "VERIFIED_DIRECT"
        ? directRows(snapshot, current) : pick.mode === "EXPLICIT_STREAM" ? alive(snapshot) : [];
    if (pick.mode === "VERIFIED_DIRECT" && eligible.length !== 1)
        return null;
    const match = eligible.find(row => row.node === pick.node && serial(row.serial) === pick.serial &&
                                      row.node.audio === pick.audio);
    // The caller may act only on this exact, still-live object. We never return
    // a reusable integer ID. This proof does not implement any mutation.
    return match ? match.node : null;
}
