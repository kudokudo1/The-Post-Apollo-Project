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
