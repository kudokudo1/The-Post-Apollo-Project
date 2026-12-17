// Presentation math only: playback authority remains with the caller.
const minimumRadius = 18
const maximumRadius = 49
const linearSpeed = 33 // visual tape units per playback second

function hubRadius() { return minimumRadius }

function progress(position, duration) {
    if (!Number.isFinite(position) || !Number.isFinite(duration) || duration <= 0 || position < 0)
        return -1
    return Math.max(0, Math.min(1, position / duration))
}

function radii(fraction) {
    // An unknown/stream duration has no invented completion or draining.
    const p = !Number.isFinite(fraction) || fraction < 0 ? 0.5 : Math.min(1, fraction)
    const hub = minimumRadius * minimumRadius
    const capacity = maximumRadius * maximumRadius - hub
    // Equal thickness: r² (minus the fixed hub) is proportional to tape length.
    return [Math.sqrt(hub + capacity * (1 - p)), Math.sqrt(hub + capacity * p)]
}

function advance(angle, radius, seconds, rate) {
    if (![angle, radius, seconds, rate].every(Number.isFinite) || radius <= 0)
        return 0
    return ((angle + seconds * rate * linearSpeed / radius * 180 / Math.PI) % 360 + 360) % 360
}
