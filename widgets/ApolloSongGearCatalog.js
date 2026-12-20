.pragma library

var entries = [
    { type: "usb-c", label: "USB-C", connector: "usb-c", head: "digital", length: 2 },
    { type: "speaker", label: "Speaker", connector: "3.5 mm", head: "speaker", length: 1 },
    { type: "microphone", label: "Mic", connector: "3.5 mm", head: "microphone", length: 1 },
    { type: "analog", label: "3.5 mm", connector: "3.5 mm", head: "analog", length: 2, inlineMode: false },
    { type: "analog-mode", label: "3.5 ST/MONO", connector: "3.5 mm", head: "analog", length: 2, inlineMode: true }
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
