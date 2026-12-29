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
