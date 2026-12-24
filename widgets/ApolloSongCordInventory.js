.pragma library

// Shell-engine registrations are views of authoritative ApolloSong instances.
// No layout request can mutate a cable through this inventory.
const live = new Set();
function register(cord) { live.add(cord); }
let receiverTrace = null;
function unregister(cord) {
    if (receiverTrace === cord) receiverTrace = null;
    live.delete(cord);
}
// Trace only the unambiguous cord on the actual selected display. The
// inventory never hands the Receiver a plug, a reservation or a route setter.
function traceConnectedPort(screen, id) {
    if (!screen || typeof id !== "string" || !id) return false;
    let found = null;
    for (const cord of live) {
        if (cord.sourceScreen !== screen || !cord.traceHeadAt(id)) continue;
        if (found) return false;
        found = cord;
    }
    if (!found || !found.traceFittedSocket(id)) return false;
    if (receiverTrace && receiverTrace !== found) receiverTrace.clearFittedTrace();
    receiverTrace = found;
    return true;
}
// Read-only native-frame pilot: never borrow another cord's head or let a
// second cable be stranded in its old output buffer after moving a module.
function prepareOpticalEthernetFrame(output, proposal) {
    if (!output) return null;
    let found = null;
    for (const cord of live) {
        if (!cord.ownsOpticalSocketForPaint()) continue;
        if (found || cord.sourceScreen !== output || cord.layoutConnector !== "ethernet") return null;
        found = cord;
    }
    return found?.prepareOpticalEthernetFrame(proposal) ?? null;
}
function outputKey(screen) {
    const n = screen?.name;
    return typeof n === "string" && /^[A-Za-z0-9][A-Za-z0-9_.:/@+\-]{0,116}$/.test(n) ? "output:" + n : "";
}
function collect(factory, screens) {
    const cords = [], ids = new Set(), outputs = {}, sockets = {}, ambiguous = new Set();
    for (const screen of screens) {
        const key = outputKey(screen);
        if (!key || key in outputs) throw Error("Display identity unavailable or ambiguous");
        outputs[key] = [screen.width,screen.height];
    }
    for (const cord of live) {
        if (!cord.layoutCatalogued) continue;
        const stock = !/^apollosong-gear-[1-9][0-9]{0,8}$/.test(cord.cordId);
        if (factory && !stock) continue;
        const output = outputKey(cord.sourceScreen);
        if (!output || !(output in outputs)) throw Error("Cord has no verified display: " + cord.cordId);
        if (!factory && cord.layoutAdapterRepresentable?.() === false)
            throw Error("Return the inline switch adapter to its original cord before saving this layout: " + cord.cordId);
        if (!factory && cord.layoutSessionOnlyAttached===true)
            throw Error("Detach this cable from temporary portable storage before saving a layout: " + cord.cordId);
        const record = cord.layoutRecord(factory, output);
        if (!record) throw Error("Open the owning panel or finish the drag: " + cord.cordId);
        if (ids.has(record.id)) throw Error("Duplicate cord identity: " + record.id);
        ids.add(record.id);
        cords.push(record);
    }
    // Material ownership comes from each runtime's typed provider, not from
    // screen geometry. Never resolve a duplicate ID onto a different output.
    for (const cord of live) {
        if (!cord.layoutCatalogued) continue;
        const output = outputKey(cord.sourceScreen);
        for (const row of cord.layoutSockets(output)) {
            if (ambiguous.has(row.id)) continue;
            const known = sockets[row.id];
            if (known && (known.output !== row.output || known.connector !== row.connector)) {
                delete sockets[row.id];
                ambiguous.add(row.id);
                continue;
            }
            if (!known || (!known.exposed && row.exposed)) sockets[row.id] = row;
        }
    }
    if (!cords.length) throw Error("No ApolloSong cords registered yet");
    return {layout:{version:1,cords}, outputs, sockets};
}

// A preview is not permission. Resolve all instances afresh before any
// reservation is changed; don't treat a generated plan as an audio action.
function prepareApply(preview, screens) {
    if (!preview?.visualOnly || !Array.isArray(preview.cords))
        throw Error("Preview a layout before applying it");
    const current = collect(false, screens).layout.cords;
    const active = [...live].filter(cord => cord.layoutCatalogued);
    if (active.some(cord => cord.captured || cord.layoutMotionActive()))
        throw Error("Finish the active cable drag first");
    const byId = new Map(active.map(cord => [cord.cordId, cord]));
    const now = new Map(current.map(cord => [cord.id, cord]));
    const entries = [], seatOwners = new Set(), seen = new Set();
    for (const wanted of preview.cords) {
        const cord = byId.get(wanted.id), snapshot = now.get(wanted.id);
        if (!cord || !snapshot || seen.has(wanted.id) || wanted.kind !== snapshot.kind
                || wanted.origin !== snapshot.origin || wanted.output !== snapshot.output
                || !Array.isArray(wanted.ends) || wanted.ends.length !== 2)
            throw Error("This layout changes the current cord inventory or monitor; nothing moved");
        seen.add(wanted.id);
        const ends = wanted.ends.map((end, n) => {
            const existing = snapshot.ends[n];
            if (end.head !== existing.head)
                throw Error("Cable head identity changed: " + wanted.id);
            const seat = typeof end.socket === "string" ? end.socket : "";
            if (seat && seatOwners.has(seat))
                throw Error("Two heads want the same socket: " + seat);
            if (seat) seatOwners.add(seat);
            const unchanged = seat ? seat === existing.socket : end.unplaced === true
                ? existing.unplaced === true
                : !existing.socket && end.x === existing.x && end.y === existing.y && end.angle === existing.angle;
            return {target:end, unchanged};
        });
        const unchanged = ends.every(e => e.unchanged) && wanted.mode === snapshot.mode;
        if (unchanged) continue; // Includes exact protected stock or covered homes.
        if (!cord.layoutCanRestore || snapshot.origin !== "spawned")
            throw Error("Layout would move a protected stock or audio cord: " + wanted.id);
        const op = cord.makeVisualRestore(wanted.mode, ends);
        if (!op) throw Error("A socket is missing, occupied, or out of reach: " + wanted.id);
        entries.push(op);
    }
    if (seen.size !== current.length)
        throw Error("This layout adds or removes cords; nothing moved");
    return entries;
}

function commitApply(entries) {
    const touched = [];
    try {
        for (const entry of entries) {
            touched.push(entry);
            if (!entry.commit()) throw Error("A cord changed during Apply; no layout was applied");
        }
    } catch (error) {
        for (const entry of touched.reverse()) entry.rollback();
        throw error;
    }
    return entries.length;
}

function planRoster(preview, screens) {
    if (!preview?.visualOnly || !Array.isArray(preview.cords))
        throw Error("Preview a layout before applying it");
    const snapshot = collect(false,screens).layout.cords;
    const existing = new Map(snapshot.map(c => [c.id,c]));
    const desired = new Map(preview.cords.map(c => [c.id,c]));
    if (existing.size !== snapshot.length || desired.size !== preview.cords.length)
        throw Error("Cord IDs must be unique");
    const remove = snapshot.filter(c => !desired.has(c.id));
    const add = preview.cords.filter(c => !existing.has(c.id));
    if (!remove.length && !add.length) return null;
    const loose = e => !e.socket && !e.unplaced && [e.x,e.y,e.angle].every(Number.isFinite);
    if (remove.some(c => c.origin !== "spawned" || !c.ends.every(loose)))
        throw Error("Unplug the extra spawned cord before replacing this layout; nothing moved");
    if (add.some(c => c.origin !== "spawned" || c.ends.length !== 2
            || !c.ends.every(e => (loose(e) || e.socket) && e.status === "ready")))
        throw Error("Saved cord positions are unavailable; nothing moved");
    const attached = add.some(c => c.ends.some(e => !!e.socket));
    if (attached && remove.length)
        throw Error("Restore attached additions separately from removing extra cords; nothing moved");
    // Revalidate every retained cable with the exact same transaction
    // checker. Roster edits cannot combine with an in-place reseat yet.
    const retained = preview.cords.filter(c => existing.has(c.id));
    if (prepareApply({visualOnly:true,cords:[...retained,...remove]},screens).length)
        throw Error("Restore the loose roster separately from changing existing seats; nothing moved");
    return {remove:remove.map(c => c.id), add, attached, outputKey};
}

function rosterMatches(preview, screens, added) {
    try {
        return prepareApply(preview,screens).length === 0 && added.every(id =>
            [...live].some(cord => cord.cordId === id && cord.layoutNewRosterFits()));
    } catch (_) { return false; }
}
