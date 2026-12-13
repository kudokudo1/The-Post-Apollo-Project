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


// Real local review is separate from the historical synthetic wire vectors.
// A loaded owner snapshot is NOT proof that the disk or recipient is current.
function savedReview(draft, selection, selectedId) {
    var value = canonical(draft);
    if (!value || !value.noteSelected || value.fields.length === 0
            || !selection || typeof selection.sourceHash !== "string"
            || !/^[0-9a-f]{64}$/.test(selection.sourceHash)
            || !Array.isArray(selection.notes) || selection.notes.length > 100
            || typeof selectedId !== "string") return null;
    var matches = selection.notes.filter(function(n) {
        return n && n.id === selectedId;
    });
    if (matches.length !== 1) return null;
    var n = matches[0];
    if (!/^n[1-9][0-9]{0,9}$/.test(n.id) || Number(n.id.slice(1)) > 1000000000
            || !Number.isInteger(n.revision) || n.revision < 1 || n.revision > 1000000000
            || typeof n.title !== "string" || !n.title.length || n.title.length > 120)
        return null;
    return {reviewOnly:true, recipient:"CLAUDE CODE // UNVERIFIED",
        audience:"UNVERIFIED", purpose:"PROPOSED NOTE RETRIEVAL",
        note:n.id,title:n.title,revision:n.revision,sourceHash:selection.sourceHash,
        operation:"notes.read",fields:value.fields.slice(),seconds:value.seconds,
        uses:1,grantsEnabled:false,externalReleaseEnabled:false};
}


// Metadata for a prospective protected consent request; never an approval.
// No private title/body or caller-asserted identity is carried in this wire.
function releaseIntent(review) {
    if (!review || Object.keys(review).sort().join(",") !==
            "audience,externalReleaseEnabled,fields,grantsEnabled,note,operation,purpose,recipient,reviewOnly,revision,seconds,sourceHash,title,uses"
            || review.reviewOnly !== true || review.grantsEnabled !== false
            || review.externalReleaseEnabled !== false || review.uses !== 1
            || review.recipient !== "CLAUDE CODE // UNVERIFIED"
            || review.audience !== "UNVERIFIED"
            || review.purpose !== "PROPOSED NOTE RETRIEVAL"
            || review.operation !== "notes.read"
            || typeof review.note !== "string" || !/^n[1-9][0-9]{0,9}$/.test(review.note)
            || Number(review.note.slice(1)) > 1000000000
            || !Number.isInteger(review.revision) || review.revision < 1 || review.revision > 1000000000
            || typeof review.sourceHash !== "string" || !/^[0-9a-f]{64}$/.test(review.sourceHash)
            || !canonical({noteSelected:true,fields:review.fields,seconds:review.seconds})
            || review.fields.length === 0)
        return null;
    return {contract:"pa.ai-note-release-intent.v0", capability:"notes.read",
        arguments:{note:review.note,revision:review.revision},sourceHash:review.sourceHash,
        fields:review.fields.slice(),seconds:review.seconds,uses:1,
        requestedAdapter:"claude-code",purpose:"note-retrieval",audience:"unverified"};
}
