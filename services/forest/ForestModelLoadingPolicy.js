.pragma library

// Presentation only: B0 and P0 are two separately validated read-only
// receipts, never evidence of execution admission or model readiness.
function phase(inventory, residency) {
    if (!inventory || !residency) return "idle";
    if (inventory.scanning || residency.scanning) return "running";
    if (inventory.status === "UNAVAILABLE" || residency.status === "UNAVAILABLE") return "failure";
    if (inventory.status === "REACHABLE" && residency.status === "OBSERVED") return "success";
    return "idle"; // NOT_CHECKED, expired STALE and incomplete owner projections
}
function progress(inventory, residency) {
    if (!inventory || !residency) return -1;
    // Exactly two owner readbacks, not a timed estimate. The success tip
    // remains reserved for explicit dual receipt by LoadingOuroboros.
    return ((inventory.status === "REACHABLE" ? 1 : 0)
        + (residency.status === "OBSERVED" ? 1 : 0)) / 2;
}
