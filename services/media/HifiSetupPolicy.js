// PipeWire ids and object.serial are graph-epoch values, never saved.
function outputTuple(item) {
    if (!item) return null
    const p=item.properties || {}
    const name=String(p["node.name"] || item.name || "")
    const rawSerial=p["object.serial"]
    if (typeof rawSerial==="number" && !Number.isSafeInteger(rawSerial)) return null
    const serial=String(rawSerial ?? "")
    if (!/^[A-Za-z0-9_.-]{1,128}$/.test(name) || !/^[1-9][0-9]{0,19}$/.test(serial))
        return null
    let hardware=""
    for (const key of ["device.serial","api.bluez5.address","device.bus-path"]) {
        const id=p[key]
        if (typeof id==="string" && /^[A-Za-z0-9_.:-]{3,160}$/.test(id)
                && !/^(?:unknown|none|default|0+)$/i.test(id)) {
            hardware=key+"="+id
            break
        }
    }
    // Fixed PCI placement can be a stable name even if the ALSA sink
    // does not expose its parent's device.serial. Never infer USB identity.
    if (!hardware && /^alsa_output\.pci-[A-Fa-f0-9_:.\-]+\.[A-Za-z0-9_.-]+$/.test(name))
        hardware="fixed-pci"
    const key=hardware ? name+"|"+hardware : ""
    return {name, serial, key}
}
function cleanFolder(raw) {
    if (typeof raw!=="string" || raw.length>2000 || !raw.startsWith("/") ||
            /[\x00-\x1f"\\]/.test(raw) || raw==="/")
        return ""
    return raw
}
function folderFromUrl(value) {
    const url=String(value || "")
    if (!url.startsWith("file:///") || /[?#]/.test(url))
        return ""
    try { return cleanFolder(decodeURIComponent(url.slice(7))) }
    catch (_) { return "" }
}
function decode(text) {
    const p=JSON.parse(text)
    if (!p || p.version!==1 || typeof p.enabled!=="boolean") return null
    const guardedRadio=p.guardedRadio===true
    if (!p.enabled) return {version:1,enabled:false,shared:p.shared===true,guardedRadio}
    if (!cleanFolder(p.folder) || typeof p.key!=="string" ||
            !/^[A-Za-z0-9_.:-]{1,128}\|(fixed-pci|device\.serial=[A-Za-z0-9_.:-]+|api\.bluez5\.address=[A-Za-z0-9_.:-]+|device\.bus-path=[A-Za-z0-9_.:-]+)$/.test(p.key))
        return null
    return {version:1,enabled:true,folder:p.folder,key:p.key,guardedRadio}
}
function match(options,key) {
    if (!key) return null
    const candidates=options.map(outputTuple).filter(n=>n && n.key===key)
    return candidates.length===1 ? candidates[0] : null
}
