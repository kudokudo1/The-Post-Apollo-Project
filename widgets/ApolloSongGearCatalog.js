.pragma library

var entries = [
    { type: "usb-c-storage", label: "USB-C Drive", connector: "usb-c", head: "storage", length: 2 },
    { type: "usb-c-rs232", label: "USB-C / RS232", connector: "usb-c-rs232", head: "serial", length: 2 },
    { type: "usb-c", label: "USB-C", connector: "usb-c", head: "digital", length: 2 },
    { type: "speaker", label: "Speaker", connector: "3.5 mm", head: "speaker", length: 1 },
    { type: "microphone", label: "Mic", connector: "3.5 mm", head: "microphone", length: 1 },
    { type: "analog", label: "3.5 mm", connector: "3.5 mm", head: "analog", length: 2, inlineMode: false },
    { type: "analog-mode", label: "3.5 ST/MONO", connector: "3.5 mm", head: "analog", length: 2, inlineMode: true },
    { type: "ethernet", label: "Ethernet", connector: "ethernet", head: "ethernet", length: 2 },
    { type: "hdmi", label: "HDMI", connector: "hdmi", head: "hdmi", length: 2 },
    { type: "rca:right", label: "RCA Red", connector: "rca:right", head: "rca", channel: "right", length: 2 },
    { type: "rca:video", label: "RCA Yellow", connector: "rca:video", head: "rca", channel: "video", length: 2 },
    { type: "rca:left", label: "RCA White", connector: "rca:left", head: "rca", channel: "left", length: 2 }
];
function get(type) { return entries.find(row => row.type === type) ?? null; }
function allocate(type, serial) {
    const kind = get(type);
    return kind && Number.isSafeInteger(serial) && serial > 0
        ? Object.assign({}, kind, { id: "apollosong-gear-" + serial }) : null;
}
// Reserve a grid cell large enough for both ends. Detached pieces never auto-seat.
function origin(index, width, height) {
    if (!Number.isSafeInteger(index) || index < 0 || width < 230 || height < 200) return null;
    const cols = Math.max(1, Math.min(3, Math.floor((width * .55 - 26) / 136)));
    const rows = Math.max(1, Math.min(4, Math.floor((height - 160) / 94)));
    if (index >= cols * rows) return null;
    return { x: 42 + index % cols * 136, y: 102 + Math.floor(index / cols) * 94 };
}

function anchoredOrigin(landing, width, height, occupied) {
    if (!landing || !Number.isFinite(landing.x) || !Number.isFinite(landing.y)
            || !Number.isFinite(landing.width) || !Number.isFinite(landing.height)) return null;
    const left = Math.max(18, landing.x + 6), right = Math.min(width - 12, landing.x + landing.width - 6);
    const top = Math.max(12, landing.y + 6), bottom = Math.min(height - 12, landing.y + landing.height - 6);
    // Two-ended gear needs its entire 90×70 visual footprint, with parking tiles separated.
    for (let y = top; y + 70 <= bottom; y += 84)
        for (let x = left; x + 90 <= right; x += 108)
            if (!occupied.some(p => Math.abs(p.x - x) < 100 && Math.abs(p.y - y) < 78))
                return {x, y};
    return null;
}
