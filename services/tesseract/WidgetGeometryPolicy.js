.pragma library

// Presentation preferences only. Visibility intent is data; only the mounted widget owner acts.
// Requested coordinates are output-local logical pixels, not observed margins.
var version = 2;
var maxBytes = 16384;
var widgetIds = ["prism", "tomograph", "cherry", "creation-station", "soul", "git", "company", "cpu", "finance", "tasks", "time", "forest", "hub", "camera", "hospital", "shelf", "music-creation-station", "mixer", "network", "notifications", "appcontrol", "weather", "trash"]; // Explicit owner registration; expand with migrations.
var sizeLevels = ["compact", "expanded", "large"];

// Each enrolled owner has an explicit exact ladder; existing records keep the same schema.
function levelsFor(widgetId) {
    if(widgetId==="trash")return ["compact","medium","large","full"];
    if(widgetId==="appcontrol")return ["standard","large","wider","max"];
    if(widgetId==="weather")return ["compact","medium","large","fullscreen"];
    // Network formerly stored fixed; accept it only for backward-compatible readback.
    if(widgetId==="network")return ["fixed","compact","expanded","tall","large","fullscreen"];
    if(widgetId==="notifications")return ["local-width-owner"];
    if(widgetId==="shelf")return ["compact","medium","expanded","full"];
    if(widgetId==="music-creation-station")return ["fixed"];
    if(widgetId==="mixer")return ["local-size-owner"];
    if(widgetId==="hub")return ["compact","standard","large","fullscreen"];
    if(widgetId==="camera")return ["compact","expanded","fullscreen"];
    if(widgetId==="hospital")return ["width-0","width-1","width-2","width-3"];
    if(widgetId==="finance")return ["compact","expanded","tall","large","fullscreen"];
    if(widgetId==="tasks"||widgetId==="time")return ["compact","expanded","tall","large"];
    if(widgetId==="forest")return ["compact","tall","full-height","full-width"];
    return sizeLevels;
}
function record(value,widgetId) {
    if (!value || typeof value !== "object" || Array.isArray(value)
            || Object.keys(value).sort().join(",") !== "dimensionLocked,keepOpen,level,position,positionLocked,startupReopen")
        return null;
    if (levelsFor(widgetId).indexOf(value.level) < 0
            || typeof value.positionLocked !== "boolean"
            || typeof value.dimensionLocked !== "boolean"
            || typeof value.keepOpen !== "boolean"
            || typeof value.startupReopen !== "boolean") return null;
    var pos = value.position;
    if (pos !== null) {
        if (!pos || typeof pos !== "object" || Array.isArray(pos)
                || Object.keys(pos).sort().join(",") !== "output,x,y"
                || typeof pos.output !== "string" || !/^[A-Za-z0-9_.:-]{1,128}$/.test(pos.output)
                || !Number.isSafeInteger(pos.x) || !Number.isSafeInteger(pos.y)
                || Math.abs(pos.x) > 1000000 || Math.abs(pos.y) > 1000000) return null;
        pos = { output: pos.output, x: pos.x, y: pos.y };
    }
    if (value.positionLocked && pos === null) return null;
    return { level: value.level, position: pos,
             positionLocked: value.positionLocked, dimensionLocked: value.dimensionLocked,
             keepOpen: value.keepOpen, startupReopen: value.startupReopen };
}

function initialDocument() { return { version: version, records: {} }; }

function validate(doc) {
    if (!doc || typeof doc !== "object" || Array.isArray(doc))
        return { ok: false, reason: "INVALID_DOCUMENT" };
    if (doc.version !== 1 && doc.version !== version)
        return { ok: false, reason: "UNSUPPORTED_VERSION" };
    if (Object.keys(doc).sort().join(",") !== "records,version"
            || !doc.records || typeof doc.records !== "object" || Array.isArray(doc.records))
        return { ok: false, reason: "INVALID_DOCUMENT" };
    var clean = initialDocument();
    var ids = Object.keys(doc.records);
    for (var i = 0; i < ids.length; i++) {
        var id = ids[i];
        if (widgetIds.indexOf(id) < 0) return { ok: false, reason: "UNKNOWN_WIDGET" };
        var input = doc.records[id];
        // V1 has no lifecycle consent. Migrate in memory only; explicit
        // save writes V2 to the same path. Reject V1 with extra fields.
        if (doc.version === 1) {
            if (id !== "prism") return { ok: false, reason: "UNKNOWN_WIDGET" };
            if (!input || typeof input !== "object" || Array.isArray(input)
                    || Object.keys(input).sort().join(",") !== "dimensionLocked,level,position,positionLocked")
                return { ok: false, reason: "INVALID_RECORD" };
            input = { level: input.level, position: input.position,
                positionLocked: input.positionLocked, dimensionLocked: input.dimensionLocked,
                keepOpen: false, startupReopen: false };
        }
        var normalized = record(input,id);
        if (!normalized) return { ok: false, reason: "INVALID_RECORD" };
        clean.records[id] = normalized;
    }
    return { ok: true, document: clean };
}

function parse(raw) {
    if (typeof raw !== "string" || raw.length > maxBytes)
        return { ok: false, reason: "INVALID_SIZE" };
    try { return validate(JSON.parse(raw)); }
    catch (error) { return { ok: false, reason: "INVALID_JSON" }; }
}

function put(doc, id, value) {
    var base = validate(doc);
    if (!base.ok) return base;
    if (widgetIds.indexOf(id) < 0) return { ok: false, reason: "UNKNOWN_WIDGET" };
    var next = record(value,id);
    if (!next) return { ok: false, reason: "INVALID_RECORD" };
    base.document.records[id] = next;
    return base;
}

// A record from another output must not silently apply its geometry there.
function forOutput(doc, id, output) {
    var base = validate(doc);
    if (!base.ok || widgetIds.indexOf(id) < 0) return null;
    var value = base.document.records[id];
    if (!value) return null;
    if (value.position && value.position.output !== output)
        return { level: value.level, position: null, positionLocked: false,
                 dimensionLocked: value.dimensionLocked, keepOpen: value.keepOpen,
                 startupReopen: value.startupReopen, positionDeferred: true };
    return { level: value.level, position: value.position,
             positionLocked: value.positionLocked, dimensionLocked: value.dimensionLocked,
             keepOpen: value.keepOpen, startupReopen: value.startupReopen,
             positionDeferred: false };
}
