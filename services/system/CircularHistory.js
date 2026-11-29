// G4a: private numeric storage; no QML binding or telemetry ownership.
// Consumers receive independent chronological arrays, never backing slots.
// Missing samples are not fabricated: caller must handle unavailable data.
function create(capacity) {
    if (!Number.isInteger(capacity) || capacity < 1 || capacity > 65536)
        throw new RangeError("Invalid history capacity");
    return { capacity: capacity, slots: new Array(capacity), start: 0, size: 0 };
}

function append(buffer, value) {
    if (typeof value !== "number" || !Number.isFinite(value))
        throw new TypeError("History requires a finite numeric measurement");
    if (buffer.size < buffer.capacity) {
        buffer.slots[(buffer.start + buffer.size) % buffer.capacity] = value;
        buffer.size++;
    } else {
        buffer.slots[buffer.start] = value;
        buffer.start = (buffer.start + 1) % buffer.capacity;
    }
}

function snapshot(buffer) {
    const result = new Array(buffer.size);
    for (let i = 0; i < buffer.size; i++)
        result[i] = buffer.slots[(buffer.start + i) % buffer.capacity];
    return result;
}

function clear(buffer) {
    buffer.start = 0;
    buffer.size = 0;
}
