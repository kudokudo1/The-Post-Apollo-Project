// Read-only correlation. Never infer a physical identity from a name alone.
function buckets(groups, devices, status) {
    const result = [];
    const unresolved = [];
    const usable = status === "ok";
    for (const device of devices) {
        const parts = String(device.identifier).split(":");
        const vendor = Number(parts[0]);
        const product = Number(parts[1]);
        const candidates = usable && parts.length >= 3
            ? groups.filter(g => g.transport === "usb"
                && g.vendor && g.product
                && parseInt(g.vendor, 16) === vendor
                && parseInt(g.product, 16) === product
                && g.endpoints.some(e => e.name === device.name))
            : [];
        if (candidates.length !== 1) {
            unresolved.push(device);
            continue;
        }
        const group = candidates[0];
        let bucket = result.find(b => b.id === group.id);
        if (!bucket) {
            bucket = {id: group.id, name: group.name, endpoints: group.endpoints,
                      categories: group.categories, devices: []};
            result.push(bucket);
        }
        bucket.devices.push(device);
    }
    if (unresolved.length)
        result.push({id: "", name: "Unresolved input interfaces", endpoints: [],
                     categories: [], devices: unresolved});
    return result;
}
