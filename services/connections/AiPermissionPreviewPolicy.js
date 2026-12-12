.pragma library

// Static UI draft only. Never grants, sends, retrieves or starts a session.
function fieldNames() {
    return ["id", "title", "revision", "body"];
}

function durations() {
    return [30, 60, 120];
}

function blank() {
    return {noteSelected: false, fields: [], seconds: 30};
}

function canonical(draft) {
    if (!draft || typeof draft !== "object"
            || Array.isArray(draft)
            || Object.keys(draft).sort().join(",") !== "fields,noteSelected,seconds"
            || typeof draft.noteSelected !== "boolean"
            || !Array.isArray(draft.fields)
            || durations().indexOf(draft.seconds) < 0)
        return null;
    var fields = fieldNames().filter(function(f) {
        return draft.fields.indexOf(f) >= 0;
    });
    if (fields.length !== draft.fields.length
            || fields.some(function(f, i) { return f !== draft.fields[i]; })
            || (!draft.noteSelected && fields.length !== 0))
        return null;
    return {noteSelected: draft.noteSelected, fields: fields, seconds: draft.seconds};
}

function selectNote(draft) {
    var value = canonical(draft);
    if (!value) return blank();
    return {noteSelected: !value.noteSelected, fields: [], seconds: value.seconds};
}

function toggleField(draft, field) {
    var value = canonical(draft);
    if (!value || !value.noteSelected || fieldNames().indexOf(field) < 0)
        return value || blank();
    return {noteSelected: true, seconds: value.seconds,
        fields: fieldNames().filter(function(f) {
            return f === field ? value.fields.indexOf(f) < 0 : value.fields.indexOf(f) >= 0;
        })};
}

function setDuration(draft, seconds) {
    var value = canonical(draft);
    if (!value) return blank();
    if (durations().indexOf(seconds) >= 0) value.seconds = seconds;
    return value;
}

function review(draft) {
    var value = canonical(draft);
    if (!value || !value.noteSelected || value.fields.length === 0)
        return null;
    return {simulated: true, recipient: "CLAUDE CODE // UNVERIFIED",
        audience: "fixture-audience", purpose: "fixture-read",
        note: "n1", title: "Synthetic lantern", revision: 1,
        operation: "notes.read", fields: value.fields.slice(), seconds: value.seconds,
        uses: 1, grantsEnabled: false, externalReleaseEnabled: false};
}
