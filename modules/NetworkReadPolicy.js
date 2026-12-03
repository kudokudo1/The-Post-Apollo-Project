.pragma library

// Pure presentation/read policy. No commands, mutations or additional timers.
function signalPercent(strength) {
    if (typeof strength !== "number" || !isFinite(strength)) return 0;
    return Math.round(Math.max(0, Math.min(1, strength)) * 100);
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
    const line = String(raw || "").split(/\r?\n/).find(line => line.includes(":ethernet:"));
    if (!line) return {name: "", connected: false};
    const parts = line.split(":");
    const name = validInterface(parts[0]) ? parts[0] : "";
    return {name: name, connected: !!name && parts[2] === "connected"};
}
