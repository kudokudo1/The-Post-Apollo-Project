.pragma library

// Shell-engine registrations are views of authoritative ApolloSong instances.
// No layout request can mutate a cable through this inventory.
const live = new Set();
function register(cord) { live.add(cord); }
function unregister(cord) { live.delete(cord); }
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
