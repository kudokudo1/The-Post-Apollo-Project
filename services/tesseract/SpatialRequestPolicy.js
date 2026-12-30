.pragma library

// A single selected backend receives a validated spatial intent. Projector owns its own spatial request identity. No retry or
// fallback on refusal. An accepted local request is NOT a native receipt.
function reject(reason) { return { accepted: false, state: "rejected", reason: reason }; }

function validate(widget, operation, args) {
    if (widget !== "projector" && widget !== "company" && widget !== "creation-station" && widget !== "soul") return "UNKNOWN_WIDGET";
    if (!args || typeof args !== "object" || Array.isArray(args)) return "INVALID_ARGUMENTS";
    var keys = Object.keys(args).sort().join(",");
    if (operation === "size") {
        if (keys !== "level" || typeof args.level !== "string" || !args.level)
            return "INVALID_ARGUMENTS";
        return "";
    }
    if (widget !== "projector" && widget !== "creation-station" && widget !== "soul") return "UNSUPPORTED_OPERATION";
    if (operation === "size_tick") {
        if (keys !== "tick" || !Number.isInteger(args.tick) || args.tick < 0 || args.tick > 100)
            return "INVALID_ARGUMENTS";
        return "";
    }
    if (operation === "move") {
        if (keys !== "output,x,y" || typeof args.output !== "string" || !args.output
                || !Number.isFinite(args.x) || !Number.isFinite(args.y))
            return "INVALID_ARGUMENTS";
        return "";
    }
    if (operation === "preset") {
        if (keys !== "horizontal,output,vertical" || typeof args.output !== "string" || !args.output
                || [0, 0.5, 1].indexOf(args.horizontal) < 0 || [0, 0.5, 1].indexOf(args.vertical) < 0)
            return "INVALID_ARGUMENTS";
        return "";
    }
    if (operation === "reset") return keys === "" ? "" : "INVALID_ARGUMENTS";
    return "UNSUPPORTED_OPERATION";
}

function dispatch(backend, widget, operation, args) {
    var reason = validate(widget, operation, args);
    if (reason) return reject(reason);
    if (!backend || typeof backend.submit !== "function") return reject("BACKEND_UNAVAILABLE");
    // Exact single dispatch. Future native backend must return its own
    // separately verified receipt, not inherit local acceptance semantics.
    try {
        if (backend.submit(widget, operation, args) !== true)
            return reject("OWNER_REFUSED");
    } catch (error) {
        return reject("BACKEND_FAILED");
    }
    return { accepted: true, state: "requested", reason: "", nativeConfirmed: false };
}

// Temporary adapter only. Owns no geometry state. The exact mounted owner
// performs its existing checks and layer-shell property updates.
function localBackend(projector, company, creationStation, soul) {
    return {
        submit: function(widget, operation, args) {
            var owner = widget === "projector" ? projector : widget === "company" ? company : widget === "creation-station" ? creationStation : widget === "soul" ? soul : null;
            if (!owner || owner.menuOpen !== true) return false;
            if (operation === "size") return owner.requestChassisLevel(args.level);
            if (widget !== "projector" && widget !== "creation-station" && widget !== "soul") return false;
            if (operation === "size_tick") return owner.requestSizeTick(args.tick);
            if (operation === "reset") return owner.resetPosition();
            if (!owner.screen || owner.screen.name !== args.output) return false;
            if (operation === "move") return owner.requestPosition(args.x, args.y);
            if (operation === "preset") return owner.requestPositionPreset(args.horizontal, args.vertical);
            return false;
        }
    };
}
