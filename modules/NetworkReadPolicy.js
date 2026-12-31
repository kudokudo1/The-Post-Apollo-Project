.pragma library

// Pure presentation/read policy. No commands, mutations or additional timers.
function signalPercent(strength) {
    if (typeof strength !== "number" || !isFinite(strength) || strength < 0 || strength > 1) return -1;
    return Math.round(strength * 100);
}

function validInterface(name) {
    // Linux interface names have at most 15 bytes. Reject options and unusual
    // names rather than reinterpret them. No shell is used even for valid names.
    return typeof name === "string" && /^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$/.test(name);
}

function wifiRxMbps(raw) {
    const match = String(raw || "").match(/rx bitrate:\s*([\d.]+)\s*MBit\/s/);
    const value = match ? Number(match[1]) : 0;
    return isFinite(value) && value > 0 && value <= 100000 ? String(Math.round(value)) : "0";
}

function ethernetMbps(raw) {
    const match = String(raw || "").match(/Speed:\s*(\d+(?:\.\d+)?)\s*(Mb\/s|Gb\/s)\b/);
    const value = match ? Number(match[1]) * (match[2] === "Gb/s" ? 1000 : 1) : 0;
    return isFinite(value) && value > 0 ? String(Math.round(value)) : "0";
}

function ethernetStatus(raw) {
    const rows = String(raw || "").split(/\r?\n/).map(line=>line.split(":"))
        .filter(parts=>parts[1] === "ethernet" && validInterface(parts[0]));
    // Show an observed connected wired interface before a disconnected one.
    const parts=rows.find(row=>row[2]==="connected") || rows[0];
    return parts ? {name:parts[0],connected:parts[2]==="connected"} : {name:"",connected:false};
}

// This is a link estimate, never inferred Internet throughput.
function speedLabel(raw, connected) {
    const speed=Number(raw);
    return connected && isFinite(speed) && speed>0 && speed<=100000
        ? String(Math.round(speed))+" Mb/s" : "-- Mb/s";
}

// Select an existing connected observation before an idle interface. Both
// the dock and Hub use this same ordering, so a bitrate cannot describe a
// different device than the name and signal displayed by Hub.
function preferredDevice(devices,type) {
    if (!devices) return null;
    const candidates=devices.filter(device=>device && device.type===type);
    return candidates.find(device=>device.connected===true ||
        !!device.networks?.values?.some(network=>network && network.connected===true))
        || candidates[0] || null;
}

// Nearby names are external data, not rich text or directional controls.
// Never normalize the actual identity used by NetworkManager actions.
function safeObservedName(value, fallback="UNNAMED DEVICE") {
    const name=typeof value==="string"?value:"";
    return name.length?name.slice(0,256).replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g,"\ufffd"):fallback;
}

// Connected first; otherwise a physically present carrier before an unplugged port.
function preferredWiredDevice(devices) {
    const candidates=(devices??[]).filter(device=>!!device);
    return candidates.find(device=>device.connected===true&&device.hasLink!==false)
        ||candidates.find(device=>device.hasLink===true)||candidates[0]||null;
}
function bluetoothAdapters(owner) {
    if(!owner)return [];
    const adapters=owner.adapters?.values??[];
    return adapters.length?adapters:(owner.defaultAdapter?[owner.defaultAdapter]:[]);
}
function bluetoothDevices(adapters) {
    const rows=[];
    for(const adapter of adapters??[])for(const device of adapter?.devices?.values??[])
        if(device&&!rows.includes(device))rows.push(device);
    return rows;
}
function bluetoothAdapterFor(adapters,device) {
    return (adapters??[]).find(adapter=>(adapter?.devices?.values??[]).includes(device))??null;
}
function wiredStatus(device) {
    if(device?.hasLink===false)return "CABLE UNPLUGGED";
    if(device?.connected===true)return "LINK UP";
    if(device?.hasLink===true)return "CABLE DETECTED // NOT CONNECTED";
    return "LINK STATE UNAVAILABLE";
}
