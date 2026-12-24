.pragma library

// Portable palette data only. No IO, native commands, apply or permission.
var legacyNames = Object.freeze(["red","orange","yellow","green","omnitrix","cyan",
                           "blue","magenta","purple","white","black","dark"]);
var names = Object.freeze(["red","orange","yellow","green","omnitrix","cyan",
                           "blue","magenta","rose","purple","white","black","dark"]);
function paletteNames(version) { return version===1 ? legacyNames : version===2 ? names : null; }

function exactKeys(value, keys) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false;
    var actual=Object.keys(value).sort();
    var expected=keys.slice().sort();
    return actual.length===expected.length && actual.every(function(k,i){return k===expected[i];});
}

function validColor(value) {
    return typeof value==="string" && value.length===7 && /^#[0-9a-fA-F]{6}$/.test(value);
}

function resultError(reason) { return {ok:false, reason:reason}; }

function normalize(document) {
    if (!exactKeys(document,["version","id","revision","palette"]))
        return resultError("INVALID_DOCUMENT");
    var keys=paletteNames(document.version);
    if (!keys) return resultError("UNSUPPORTED_VERSION");
    if (typeof document.id!=="string" || document.id.length>64 || !/^[a-z]/.test(document.id) || /[^a-z0-9-]/.test(document.id))
        return resultError("INVALID_ID");
    if (!Number.isSafeInteger(document.revision) || document.revision<0)
        return resultError("INVALID_REVISION");
    if (!exactKeys(document.palette,keys)) return resultError("INVALID_PALETTE_KEYS");
    var palette={};
    for (var i=0;i<keys.length;i++) {
        var key=keys[i];
        if (!validColor(document.palette[key])) return resultError("INVALID_COLOR");
        palette[key]=document.palette[key].toUpperCase();
    }
    return {ok:true, document:{version:document.version,id:document.id,revision:document.revision,palette:palette}};
}

// Editing is pure: a changed draft, not an applied or persisted revision.
// The eventual single writer must still compare against durable current state.
function editColor(document, expectedRevision, name, value) {
    var current=normalize(document);
    if (!current.ok) return current;
    var draft=current.document;
    if (draft.revision!==expectedRevision) return resultError("STALE_REVISION");
    if (paletteNames(draft.version).indexOf(name)<0 || !validColor(value)) return resultError("INVALID_EDIT");
    var color=value.toUpperCase();
    if (draft.palette[name]===color) return {ok:true, changed:false, document:draft};
    if (draft.revision>=Number.MAX_SAFE_INTEGER) return resultError("REVISION_EXHAUSTED");
    draft.palette[name]=color;
    draft.revision+=1;
    return {ok:true, changed:true, document:draft};
}
