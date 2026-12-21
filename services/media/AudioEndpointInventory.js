// Read-only PipeWire endpoint vocabulary for CPU++ Sound and route pickers.
// The consumer, not this inventory, owns selection, permissions, and writes.
function isEndpoint(node, sinkType, sourceType) {
    return !!node && !node.isStream && (node.type === sinkType
        || (sourceType !== undefined && node.type === sourceType));
}

function endpoints(backend, sinkType, sourceType) {
    const result = [];
    const nodes = backend?.ready === true && backend.nodes ? backend.nodes.values : [];
    for (const node of nodes || []) {
        if (isEndpoint(node, sinkType, sourceType)) result.push(node);
    }
    return result;
}

function label(node) {
    return node ? String(node.nickname || node.description || node.name || "Audio endpoint") : "";
}

// Intersect the current native sinks with the route owner's separately
// admitted serials. Neither a familiar name nor a transient node ID may
// stand in for a sink that has disappeared or changed.
function admittedOutputs(playbackEndpoints, admitted) {
    if (!Array.isArray(admitted)) return [];
    const serialCounts = {};
    for (const row of admitted) {
        const serial = exactSerial(row?.serial);
        if (serial) serialCounts[serial] = (serialCounts[serial] || 0) + 1;
    }
    const current = new Map();
    for (const node of playbackEndpoints || []) {
        if (node?.ready !== true) continue;
        const serial = exactSerial(node.properties?.["object.serial"]);
        if (!serial || serialCounts[serial] !== 1) continue;
        current.set(serial, current.has(serial) ? null : node);
    }
    const outputs = [];
    for (const row of admitted) {
        const serial = exactSerial(row?.serial);
        const node = serial ? current.get(serial) : null;
        if (node) outputs.push({serial, name:label(node)});
    }
    return outputs;
}

function exactSerial(value) {
    if (typeof value === "number")
        return Number.isSafeInteger(value) && value > 0 ? String(value) : "";
    return typeof value === "string" && /^[1-9][0-9]{0,19}$/.test(value)
        && (value.length < 20 || value <= "18446744073709551615") ? value : "";
}
