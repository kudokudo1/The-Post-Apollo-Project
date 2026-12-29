.pragma library

// Local JSON-owner status only. The mounted operation supplies no backup
// or SQLite locator, so positive observations of either are NOT admitted.
var SOURCES = {
    "JSON_REVIEWED_SOURCE": ["NOTES SOURCE // LAST CHECK VERIFIED",
        "The existing Notes writer confirmed its exact reviewed local source."],
    "JSON_SOURCE_EMPTY": ["NOTES SOURCE // EMPTY",
        "The existing owner confirmed that no saved notebook file is present."],
    "SOURCE_CHANGED": ["NOTES SOURCE // CHANGED",
        "The source changed. Reload Notes before checking the current source again."],
    "JSON_OWNER_BUSY": ["NOTES SOURCE // OWNER BUSY",
        "The existing writer was busy. Check again explicitly when ready."],
    "JSON_AUTHORITY_NOT_INITIALIZED": ["NOTES SOURCE // NOT INITIALIZED",
        "Recovery does not initialize storage. Open Notes first."],
    "JSON_AUTHORITY_REVIEW_REQUIRED": ["NOTES SOURCE // AUTHORITY REVIEW",
        "Notes ownership could not be confirmed. No fallback writer was used."],
    "SOURCE_REVIEW_REQUIRED": ["NOTES SOURCE // REVIEW REQUIRED",
        "A reviewed owner source is required."],
    "JSON_SOURCE_REVIEW_REQUIRED": ["NOTES SOURCE // REVIEW REQUIRED",
        "The existing local source could not be safely confirmed."]
};
var FALSE_FIELDS = ["realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                    "liveWriteReady", "canCapture", "canDecrypt", "canPreview",
                    "canClear", "canRestore", "canWriteNotes"];
var NOT_INSPECTED = ["backupStatus", "candidateStatus", "lineageStatus",
                     "branchStatus", "compositionStatus"];
var KEYS = ["version", "owner", "statusOnly", "localEvidenceOnly",
            "sourceStatus", "offsiteStatus", "keyringStatus"]
    .concat(FALSE_FIELDS, NOT_INSPECTED).sort().join(",");

function valid(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)
            || Object.keys(value).sort().join(",") !== KEYS
            || value.version !== 1 || value.owner !== "notes"
            || value.statusOnly !== true || value.localEvidenceOnly !== true
            || typeof value.sourceStatus !== "string"
            || !Object.prototype.hasOwnProperty.call(SOURCES, value.sourceStatus)
            || value.offsiteStatus !== "NOT_ENROLLED"
            || value.keyringStatus !== "NOT_INSPECTED_BY_NOTES")
        return false;
    return FALSE_FIELDS.every(k => value[k] === false)
        && NOT_INSPECTED.every(k => value[k] === "NOT_INSPECTED");
}

function view(value, available, busy, unconfirmed) {
    var words;
    if (busy === true) words = ["NOTES SOURCE // CHECKING", "Checking the existing Notes owner."];
    else if (valid(value)) words = SOURCES[value.sourceStatus];
    else if (value !== null && value !== undefined || unconfirmed === true)
        words = ["NOTES SOURCE // RESULT NOT CONFIRMED",
                 "No verified status was received. No recovery action was performed."];
    else if (available === true) words = ["NOTES SOURCE // NOT CHECKED",
                "Check the existing reviewed local source explicitly."];
    else words = ["NOTES SOURCE // NOT AVAILABLE",
                "Open Notes first or wait for its existing owner to finish."];
    return {
        sourceLabel: words[0],
        explanation: words[1],
        backupLabel: "NOTES BACKUP + LINEAGE // NOT INSPECTED",
        offsiteLabel: "OFFSITE RECOVERY // NOT ENROLLED",
        keyringLabel: "KEYRING // SHARED STATUS ABOVE; NO KEY RELEASE",
        canCheck: available === true && busy !== true,
        canRestore: false,
        canWriteNotes: false
    };
}


// Capture-scope observation is separate from ordinary source status. It
// never upgrades permission or describes a persisted backup.
function validCaptureReview(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false;
    const base=Object.assign({},value);
    delete base.captureScopeStatus;
    delete base.snapshotBytes;
    if (!valid(base) || !Number.isInteger(value.snapshotBytes)
            || value.snapshotBytes<0 || value.snapshotBytes>33554432)
        return false;
    const sourceReviewed=["JSON_SOURCE_EMPTY","JSON_REVIEWED_SOURCE"].includes(value.sourceStatus);
    if (!sourceReviewed)
        return value.captureScopeStatus==="NOT_INSPECTED" && value.snapshotBytes===0;
    if (value.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEWED")
        return value.snapshotBytes>0;
    return value.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEW_REQUIRED" && value.snapshotBytes===0;
}

function captureView(value, available, busy, unconfirmed) {
    let label="CAPTURE SCOPE // NOT REVIEWED";
    let explanation="Review current JSON source and local assets before choosing a destination.";
    if (busy===true) {
        label="CAPTURE SCOPE // REVIEWING";
        explanation="Checking the existing Notes owner's current source and asset inventory.";
    } else if (validCaptureReview(value)) {
        if(value.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEWED") {
            label="CAPTURE SCOPE // REVIEWED (NOT SAVED)";
            explanation="Last review checked "+value.snapshotBytes+" bytes of current source and assets. No backup was saved. History and branches were not inspected.";
        } else if(value.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEW_REQUIRED") {
            label="CAPTURE SCOPE // ASSET REVIEW REQUIRED";
            explanation="The current source was confirmed but its complete asset snapshot could not be verified.";
        } else {
            label="CAPTURE SCOPE // SOURCE NOT CONFIRMED";
            explanation=SOURCES[value.sourceStatus][1];
        }
    } else if (value!==null && value!==undefined || unconfirmed===true) {
        label="CAPTURE SCOPE // RESULT NOT CONFIRMED";
        explanation="No verified capture-scope observation was received.";
    } else if(available!==true) {
        label="CAPTURE SCOPE // NOT AVAILABLE";
        explanation="Open Notes first or wait for its existing owner.";
    }
    return {label:label,explanation:explanation,canReview:available===true&&busy!==true,
        destinationLabel:"DESTINATION // NOT SELECTED OR ENROLLED",canCapture:false,canRestore:false};
}
