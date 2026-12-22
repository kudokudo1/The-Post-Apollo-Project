// Only detailed process attribution belongs to this union. Summary sampling,
// fan reconciliation and alerts retain the existing SystemTelemetry owner.
function contributorKinds(requests) {
    const kinds = [];
    for (const request of requests || []) {
        if (!request || request.subscribed !== true)
            continue;
        const kind = String(request.entry && request.entry.category || "").toUpperCase();
        if (["CPU", "MEMORY", "SWAP", "STORAGE", "GPU"].includes(kind)
                && !kinds.includes(kind))
            kinds.push(kind);
    }
    return kinds;
}
