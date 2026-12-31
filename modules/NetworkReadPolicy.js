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
// Names are display-only. Never substitute a nearby or equally named device
// for the actual saved Bluetooth NetworkManager hardware address.
function savedBluetoothDeviceName(address,devices) {
    if(typeof address!=="string"||!/^([0-9A-F]{2}:){5}[0-9A-F]{2}$/i.test(address))return "";
    const names=(devices??[]).filter(d=>d?.paired===true&&d.blocked!==true&&String(d.address??"").toUpperCase()===address.toUpperCase())
        .map(d=>safeObservedName(d.name,"")).filter(Boolean);
    return names.length&&names.every(n=>n===names[0])?names[0]:"";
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

// Match only typed saved profile identity, not SSID or a displayed label.
function profileContextMatches(profiles,mode,context) {
    const rows=(profiles??[]).filter(r=>r&&r.type===mode);
    if(!context)return rows;
    if(context.receipt){const r=context.receipt;return rows.filter(p=>p.id===r.id&&p.path===r.path&&p.owner===r.owner);}
    if(Array.isArray(context.ids))return rows.filter(r=>context.ids.includes(r.id));
    if(typeof context.address==="string"&&context.address.length)return rows.filter(r=>String(r.link?.deviceAddress??"").toUpperCase()===context.address.toUpperCase());
    return [];
}
function exactProfileReceipt(a,b) {
    return !!a&&!!b&&a.id===b.id&&a.path===b.path&&a.version===b.version&&a.owner===b.owner;
}
function observationInfo(mode,observation,target,adapter,active,linkMbps) {
    if(!observation)return [];
    const live=!!target, out=[];
    if(mode==="wifi"){
        const signal=signalPercent(observation.signalStrength);
        out.push(["SIGNAL",signal>=0?signal+"%":"UNAVAILABLE"]);
        out.push(["PROFILE",observation.known===true?"SAVED":"NOT SAVED"]);
        if(live)out.push(["ADAPTER",safeObservedName(target.device?.name,"UNAVAILABLE")]);
        if(live&&target===active)out.push(["RX LINK",speedLabel(linkMbps,target.connected===true)]);
    }else if(mode==="ethernet"){
        out.push(["LINK",wiredStatus(observation)]);
        out.push(["SPEED",speedLabel(observation.linkSpeed,observation.hasLink===true)]);
        if(observation.address)out.push(["ADDRESS",safeObservedName(observation.address)]);
    }else if(mode==="bluetooth"){
        out.push(["ADAPTER",safeObservedName(adapter?.name,"UNAVAILABLE")]);
        out.push(["PAIRING",observation.paired===true?"PAIRED":"NOT PAIRED"]);
        out.push(["STATE",observation.blocked===true?"BLOCKED":observation.connected===true?"CONNECTED":"NOT CONNECTED"]);
        if(observation.address)out.push(["ADDRESS",safeObservedName(observation.address)]);
        if(observation.batteryAvailable===true&&Number.isFinite(observation.battery))out.push(["BATTERY",Math.round(Math.max(0,Math.min(1,observation.battery))*100)+"%"]);
    }
    return out;
}

// One tier policy shared by the dock and individual Wi-Fi rows. The dock
// has always rounded native fractions to integer percent before thresholds.
function signalInkName(strength){const tier=signalTier(strength);return tier==="weak"?"yellow":tier==="low"?"orange":tier==="medium"?"cyan":tier==="strong"?"magenta":"white";}
function signalTier(strength){const n=signalPercent(strength);return n<0?"unknown":n<25?"weak":n<50?"low":n<75?"medium":"strong";}

