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


var DESTINATION_STATES={
    PC_LOCAL_DIRECTORY_REVIEWED:"PC LOCAL // DIRECTORY REVIEWED",
    SCOPE_REVIEW_REQUIRED:"PC LOCAL // SOURCE OR ASSET REVIEW REQUIRED",
    DESTINATION_INVALID:"PC LOCAL // INVALID FOLDER",
    DESTINATION_CANONICAL_REQUIRED:"PC LOCAL // CHOOSE THE ACTUAL FOLDER, NOT A LINK",
    DESTINATION_NOT_INDEPENDENT:"PC LOCAL // CHOOSE A SEPARATE BACKUP FOLDER",
    DESTINATION_UNAVAILABLE:"PC LOCAL // FOLDER UNAVAILABLE",
    DESTINATION_PRIVATE_REQUIRED:"PC LOCAL // CHOOSE A PRIVATE OWNER-ONLY FOLDER",
    DESTINATION_NOT_WRITABLE:"PC LOCAL // FOLDER NOT WRITABLE",
    DESTINATION_LOCALITY_UNCONFIRMED:"PC LOCAL // STORAGE LOCALITY NOT CONFIRMED",
    DESTINATION_SPACE_INSUFFICIENT:"PC LOCAL // SPACE NOT SUFFICIENT",
    DESTINATION_CHANGED:"PC LOCAL // FOLDER CHANGED"
};
function validDestinationPath(path) {
    return typeof path==="string"&&path.length>1&&path.length<=2000&&path.startsWith("/")
        && !/[\u0000-\u001f"\\]/.test(path) && !path.endsWith("/")
        && !path.includes("//") && !path.split("/").some(v=>v==="."||v==="..");
}
function validPickerResult(data) {
    return !!data&&Object.keys(data).sort().join(",")==="folder,version"
        && data.version===1&&validDestinationPath(data.folder);
}
function validDestinationReview(data,expectedPath) {
    if(!data||Object.keys(data).sort().join(",")!=="destinationStatus,directoryIdentity,owner,path,scope,statusOnly,version"
            || data.version!==1||data.owner!=="notes"||data.statusOnly!==true
            || !Object.prototype.hasOwnProperty.call(DESTINATION_STATES,data.destinationStatus)
            || !validCaptureReview(data.scope)) return false;
    const reviewed=data.scope.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEWED";
    if(data.destinationStatus==="PC_LOCAL_DIRECTORY_REVIEWED") {
        const id=data.directoryIdentity;
        return reviewed&&validDestinationPath(data.path)&&data.path===expectedPath
            && !!id&&Object.keys(id).sort().join(",")==="device,filesystem,inode,mountId"
            && ["device","inode","mountId"].every(k=>typeof id[k]==="string"&&/^[0-9]{1,20}$/.test(id[k]))
            && ["ext2","ext3","ext4","btrfs","xfs","f2fs","zfs","vfat","exfat","ntfs3"].includes(id.filesystem);
    }
    return data.path===null&&data.directoryIdentity===null
        && (data.destinationStatus==="SCOPE_REVIEW_REQUIRED"?!reviewed:reviewed);
}
function destinationView(data,available,busy,unconfirmed) {
    let label="PC LOCAL // NOT SELECTED",detail="Choose one existing private local folder; nothing is written.";
    if(busy===true) {label="PC LOCAL // CHOOSING / REVIEWING";detail="Choose the folder explicitly. No backup will be saved.";}
    else if(validDestinationReview(data,data?.path)) {
        label=DESTINATION_STATES[data.destinationStatus];
        detail=data.destinationStatus==="PC_LOCAL_DIRECTORY_REVIEWED"?
            data.path+" // Current folder identity and available space checked; NOT ENROLLED OR SAVED."
            :"Choose another folder or explicitly review the current source and assets again.";
    } else if(data!==null&&data!==undefined||unconfirmed===true) {label="PC LOCAL // RESULT NOT CONFIRMED";detail="No verified directory selection was received.";}
    else if(available!==true) {label="PC LOCAL // REVIEW CAPTURE SCOPE FIRST";detail="Review current source and assets before selecting a folder.";}
    const reviewed=busy!==true&&validDestinationReview(data,data?.path)
        &&data.destinationStatus==="PC_LOCAL_DIRECTORY_REVIEWED";
    return {label:label,detail:detail,canChoose:available===true&&busy!==true,
        canReviewEnrollment:reviewed,canEnroll:false,
        canCapture:false,canRestore:false,nasLabel:"APOLLO NAS // NOT ENROLLED"};
}


// Read-only overview. Exact owner plan preparation and confirmation are separate actions.
function enrollmentPlanView(data) {
    const available=validDestinationReview(data,data?.path)
        &&data.destinationStatus==="PC_LOCAL_DIRECTORY_REVIEWED";
    return {available:available,label:"ENROLLMENT PLAN // REVIEW ONLY",
        marker:"One private custody marker in the chosen folder; no note data.",
        receipt:"One exact owner-held notebook/destination receipt; no overwrite.",
        retention:"RETENTION // APPEND ONLY; NO AUTOMATIC DELETE",
        boundary:"Prepare exact scope, then separately confirm enrollment. No capture, restore or NAS enrollment.",
        canEnroll:false,canCapture:false,canDelete:false,canRestore:false};
}


function validEnrollmentStatus(data) {
    return !!data&&Object.keys(data).sort().join(",")==="canCapture,canDelete,canRestore,owner,path,receiptSha256,retention,status,version"
        &&data.version===1&&data.owner==="notes"&&data.retention==="APPEND_ONLY_NO_AUTOMATIC_DELETE"
        &&data.canCapture===false&&data.canDelete===false&&data.canRestore===false
        &&["NOT_ENROLLED","HOLD","ENROLLED"].includes(data.status)
        &&(data.status==="ENROLLED"?validDestinationPath(data.path)&&/^[0-9a-f]{64}$/.test(data.receiptSha256):data.path===null&&data.receiptSha256===null);
}
function validEnrollmentPlan(data,expected,requested) {
    const p=data?.plan;
    if(!p||!requested||Object.keys(data).sort().join(",")!=="expectedReceiptSha256,plan,planSha256"
        ||!(/^[0-9a-f]{64}$/.test(data.planSha256))||!(/^[0-9a-f]{64}$/.test(data.expectedReceiptSha256))
        ||Object.keys(p).sort().join(",")!=="destinationId,directory,notebook,owner,retention,snapshotSha256,sourceHash,version"
        ||p.version!==1||p.owner!=="notes"||p.retention!=="APPEND_ONLY_NO_AUTOMATIC_DELETE"
        ||p.sourceHash!==expected||!/^nb-[0-9a-f]{32}$/.test(p.notebook)||!/^dest-[0-9a-f]{32}$/.test(p.destinationId)
        ||!(/^[0-9a-f]{64}$/.test(p.snapshotSha256))||p.directory?.path!==requested.path) return false;
    const d=p.directory.directoryIdentity, r=requested.directoryIdentity;
    return !!d&&!!r&&Object.keys(d).sort().join(",")==="device,filesystem,inode,mountId"
        &&["device","filesystem","inode","mountId"].every(k=>d[k]===r[k]);
}


function validHistoryStatus(data) {
    if(!data||Object.keys(data).sort().join(",")!=="canDelete,canRestore,count,generation,owner,receiptSha256,sequence,snapshotBytes,status,version"
        ||data.version!==1||data.owner!=="notes"||data.canDelete!==false||data.canRestore!==false
        ||!["EMPTY","HOLD","VERIFIED"].includes(data.status)) return false;
    if(data.status==="VERIFIED")return Number.isSafeInteger(data.count)&&Number.isSafeInteger(data.sequence)
        &&data.sequence>0&&data.sequence<=data.count&&/^g-[0-9]{12}-[0-9a-f]{32}$/.test(data.generation)
        &&Number(data.generation.slice(2,14))===data.sequence&&/^[0-9a-f]{64}$/.test(data.receiptSha256)
        &&Number.isInteger(data.snapshotBytes)&&data.snapshotBytes>0&&data.snapshotBytes<=33554432;
    return data.count===0&&data.sequence===0&&data.generation===null&&data.receiptSha256===null&&data.snapshotBytes===0;
}
function validHistoryPlan(data,expected,receipt) {
    const p=data?.plan;
    if(!p||Object.keys(data).sort().join(",")!=="expectedReceiptSha256,plan,planSha256"
        ||!/^[0-9a-f]{64}$/.test(data.planSha256)||!/^[0-9a-f]{64}$/.test(data.expectedReceiptSha256)
        ||Object.keys(p).sort().join(",")!=="destinationId,directoryIdentity,enrollmentReceiptSha256,generation,notebook,owner,path,previousReceiptSha256,sequence,snapshotBytes,snapshotSha256,sourceHash,version"
        ||p.version!==1||p.owner!=="notes"||p.sourceHash!==expected||p.enrollmentReceiptSha256!==receipt
        ||!validDestinationPath(p.path)||!/^nb-[0-9a-f]{32}$/.test(p.notebook)||!/^dest-[0-9a-f]{32}$/.test(p.destinationId)
        ||!/^g-[0-9]{12}-[0-9a-f]{32}$/.test(p.generation)||!Number.isSafeInteger(p.sequence)
        ||p.sequence<1||Number(p.generation.slice(2,14))!==p.sequence||!/^(ABSENT|[0-9a-f]{64})$/.test(p.previousReceiptSha256)
        ||!/^[0-9a-f]{64}$/.test(p.snapshotSha256)||!Number.isInteger(p.snapshotBytes)||p.snapshotBytes<=0||p.snapshotBytes>33554432) return false;
    const id=p.directoryIdentity;
    return !!id&&Object.keys(id).sort().join(",")==="device,filesystem,inode,mountId"
        &&["device","inode","mountId"].every(k=>typeof id[k]==="string"&&/^[0-9]{1,20}$/.test(id[k]))
        &&["ext2","ext3","ext4","btrfs","xfs","f2fs","zfs","vfat","exfat","ntfs3"].includes(id.filesystem);
}


function validRecoveryPreview(data,expected,selection) {
    if(!data||Object.keys(data).sort().join(",")!=="canDelete,canRestore,canWrite,comparison,currentSourceHash,generation,owner,receiptSha256,scope,sequence,status,version"
        ||data.version!==1||data.owner!=="notes"||data.scope!=="JSON_SOURCE_AND_ASSETS_ONLY"
        ||data.canRestore!==false||data.canWrite!==false||data.canDelete!==false)return false;
    if(data.status==="HOLD")return data.comparison===null&&data.currentSourceHash===null&&data.generation===null
        &&data.receiptSha256===null&&data.sequence===0;
    if(data.status!=="VERIFIED_PREVIEW"||!selection||data.currentSourceHash!==expected
        ||data.generation!==selection.generation||data.receiptSha256!==selection.receiptSha256
        ||!/^g-[0-9]{12}-[0-9a-f]{32}$/.test(data.generation)||data.sequence!==Number(data.generation.slice(2,14)))return false;
    const c=data.comparison;
    if(!c||Object.keys(c).sort().join(",")!=="allocationChanged,assetInventoryExact,assets,backupAssetBytes,backupReferences,backupSchema,currentAssetBytes,currentReferences,currentSchema,folderOrderChanged,folders,noteOrderChanged,notes,ownerPolicyExact,snapshotExact,sourceExact")return false;
    const bounded=(n,max)=>Number.isInteger(n)&&n>=0&&n<=max;
    const row=(r,max)=>!!r&&Object.keys(r).sort().join(",")==="backup,backupOnly,changed,current,currentOnly,same"
        &&Object.keys(r).every(k=>bounded(r[k],max))
        &&r.current===r.currentOnly+r.changed+r.same&&r.backup===r.backupOnly+r.changed+r.same;
    return row(c.notes,100)&&row(c.folders,100)&&row(c.assets,64)
        &&bounded(c.currentAssetBytes,16777216)&&bounded(c.backupAssetBytes,16777216)
        &&bounded(c.currentReferences,64)&&bounded(c.backupReferences,64)
        &&bounded(c.currentSchema,4)&&bounded(c.backupSchema,4)
        &&["allocationChanged","assetInventoryExact","folderOrderChanged","noteOrderChanged","ownerPolicyExact","snapshotExact","sourceExact"].every(k=>typeof c[k]==="boolean")
        &&(!c.snapshotExact||(c.sourceExact&&c.assetInventoryExact&&c.ownerPolicyExact))
        &&(!c.assetInventoryExact||c.assets.currentOnly+c.assets.backupOnly+c.assets.changed===0);
}


function validHistoryAudit(data,request) {
    if(!data||!request||Object.keys(data).sort().join(",")!=="anchor,canDelete,canRestore,canWrite,firstSequence,nextSequence,owner,results,status,version"
        ||data.version!==1||data.owner!=="notes"||data.canDelete!==false||data.canRestore!==false||data.canWrite!==false
        ||!Array.isArray(data.results))return false;
    if(data.status==="HOLD")return data.anchor===null&&data.firstSequence===0&&data.nextSequence===null&&data.results.length===0;
    const a=data.anchor;
    if(!a||Object.keys(a).sort().join(",")!=="count,headReceiptSha256"||!Number.isSafeInteger(a.count)
        ||a.count<0||a.count>999999999999)return false;
    if(data.status==="EMPTY")return request.anchor===null&&request.nextSequence===1&&a.count===0
        &&a.headReceiptSha256==="ABSENT"&&data.firstSequence===0&&data.nextSequence===null&&data.results.length===0;
    if(data.status!=="BATCH"||a.count<1||!/^[0-9a-f]{64}$/.test(a.headReceiptSha256)
        ||data.firstSequence!==request.nextSequence||data.firstSequence<1||data.firstSequence>a.count
        ||(request.anchor!==null&&(request.anchor.count!==a.count||request.anchor.headReceiptSha256!==a.headReceiptSha256)))return false;
    const expected=Math.min(2,a.count-data.firstSequence+1);
    if(data.results.length!==expected)return false;
    const next=data.firstSequence+expected;
    return data.nextSequence===(next<=a.count?next:null)&&data.results.every((r,i)=>
        !!r&&Object.keys(r).sort().join(",")==="receiptSha256,sequence,snapshotBytes,status"
        &&r.sequence===data.firstSequence+i&&/^[0-9a-f]{64}$/.test(r.receiptSha256)
        &&Number.isInteger(r.snapshotBytes)&&r.snapshotBytes>0&&r.snapshotBytes<=33554432
        &&["VERIFIED","FAILED"].includes(r.status)
        &&(r.sequence!==a.count||r.receiptSha256===a.headReceiptSha256));
}


function validRecoveryPlan(data,expected,request) {
    if(!data||Object.keys(data).sort().join(",")!=="canDelete,canRestore,canWrite,owner,plan,planSha256,scope,status,version"
        ||data.version!==1||data.owner!=="notes"||data.scope!=="JSON_SOURCE_AND_ASSETS_ONLY"
        ||data.canRestore!==false||data.canWrite!==false||data.canDelete!==false)return false;
    if(data.status==="HOLD")return data.plan===null&&data.planSha256===null;
    const p=data.plan;
    if(data.status!=="VERIFIED_PLAN"||!p||!request||!/^[0-9a-f]{64}$/.test(data.planSha256)
        ||Object.keys(p).sort().join(",")!=="auditAnchor,comparison,current,enrollmentReceiptSha256,generation,mode,preserveCurrent,preserveHistory,receiptSha256,requiresNewApproval,retained,sequence,targetSelected,version"
        ||p.version!==1||p.mode!=="DETACHED_REVIEW_ONLY"||p.preserveCurrent!==true||p.preserveHistory!==true
        ||p.targetSelected!==false||p.requiresNewApproval!==true||p.enrollmentReceiptSha256!==request.enrollmentReceiptSha256
        ||p.generation!==request.generation||p.receiptSha256!==request.receiptSha256
        ||!p.auditAnchor||Object.keys(p.auditAnchor).sort().join(",")!=="count,headReceiptSha256"
        ||p.auditAnchor.count!==request.auditAnchor?.count||p.auditAnchor.headReceiptSha256!==request.auditAnchor?.headReceiptSha256
        ||!Number.isSafeInteger(p.auditAnchor.count)||p.auditAnchor.count<p.sequence||!/^[0-9a-f]{64}$/.test(p.auditAnchor.headReceiptSha256)
        ||(p.sequence===p.auditAnchor.count&&p.receiptSha256!==p.auditAnchor.headReceiptSha256))return false;
    const snapshot=s=>!!s&&Object.keys(s).sort().join(",")==="assetManifestSha256,snapshotBytes,snapshotSha256,sourceHash"
        &&/^(ABSENT|[0-9a-f]{64})$/.test(s.sourceHash)&&/^[0-9a-f]{64}$/.test(s.snapshotSha256)
        &&/^[0-9a-f]{64}$/.test(s.assetManifestSha256)&&Number.isInteger(s.snapshotBytes)&&s.snapshotBytes>0&&s.snapshotBytes<=33554432;
    if(!snapshot(p.current)||!snapshot(p.retained)||p.current.sourceHash!==expected)return false;
    const c=p.comparison;
    return validRecoveryPreview({version:1,owner:"notes",scope:data.scope,status:"VERIFIED_PREVIEW",
            generation:p.generation,sequence:p.sequence,receiptSha256:p.receiptSha256,currentSourceHash:p.current.sourceHash,
            comparison:c,canRestore:false,canWrite:false,canDelete:false},expected,request)
        &&c.sourceExact===(p.current.sourceHash===p.retained.sourceHash)
        &&c.snapshotExact===(p.current.snapshotSha256===p.retained.snapshotSha256)
        &&c.assetInventoryExact===(p.current.assetManifestSha256===p.retained.assetManifestSha256);
}


function validRecoveryTarget(data,request) {
    if(!data||!request||Object.keys(data).sort().join(",")!=="canDelete,canMaterialize,canRestore,canWrite,expectedCandidateReceiptSha256,owner,status,target,targetSha256,version"
        ||data.version!==1||data.owner!=="notes"||data.canMaterialize!==false||data.canRestore!==false
        ||data.canWrite!==false||data.canDelete!==false)return false;
    if(data.status==="HOLD")return data.target===null&&data.targetSha256===null&&data.expectedCandidateReceiptSha256===null;
    const t=data.target;
    if(!["VERIFIED_TARGET","EXISTING_TARGET"].includes(data.status)||!t||!/^[0-9a-f]{64}$/.test(data.targetSha256)||!/^[0-9a-f]{64}$/.test(data.expectedCandidateReceiptSha256)
        ||Object.keys(t).sort().join(",")!=="candidateName,directoryIdentity,mode,path,planSha256,preserveCurrent,preserveHistory,requiredBytes,version"
        ||t.version!==1||t.mode!=="DETACHED_TARGET_REVIEW_ONLY"||t.planSha256!==request.planSha256
        ||t.path!==request.path||!validDestinationPath(t.path)||t.candidateName!=="notes-recovery-"+t.planSha256
        ||t.preserveCurrent!==true||t.preserveHistory!==true||!Number.isInteger(t.requiredBytes)||t.requiredBytes<=65536||t.requiredBytes>33619968)return false;
    const id=t.directoryIdentity;
    return !!id&&Object.keys(id).sort().join(",")==="device,filesystem,inode,mountId"
        &&["device","inode","mountId"].every(k=>typeof id[k]==="string"&&/^[0-9]{1,20}$/.test(id[k]))
        &&["ext2","ext3","ext4","btrfs","xfs","f2fs","zfs","vfat","exfat","ntfs3"].includes(id.filesystem);
}

function validCopyReview(data,request) {
    if(!data||!request||Object.keys(data).sort().join(",")!=="canDelete,canImport,canMaterialize,canRestore,canWrite,owner,review,reviewSha256,status,version"
        ||data.version!==1||data.owner!=="notes"||["canDelete","canImport","canMaterialize","canRestore","canWrite"].some(k=>data[k]!==false))return false;
    if(data.status==="HOLD")return data.review===null&&data.reviewSha256===null;
    const r=data.review;
    return data.status==="REVIEW_ACKNOWLEDGED"&&!!r&&/^[0-9a-f]{64}$/.test(data.reviewSha256)
        &&Object.keys(r).sort().join(",")==="expectedCandidateReceiptSha256,mode,planSha256,preserveCurrent,preserveHistory,requiresSeparateApproval,targetSha256,version"
        &&r.version===1&&r.mode==="DETACHED_COPY_REVIEW_ONLY"&&r.planSha256===request.planSha256
        &&r.targetSha256===request.targetSha256&&r.expectedCandidateReceiptSha256===request.expectedCandidateReceiptSha256
        &&r.preserveCurrent===true&&r.preserveHistory===true&&r.requiresSeparateApproval===true;
}
function validCandidateReview(data,request) {
    if(!data||!request||Object.keys(data).sort().join(",")!=="canDelete,canImport,canMaterialize,canRestore,canWrite,candidateReceiptSha256,owner,status,summary,version"
        ||data.version!==1||data.owner!=="notes"||["canDelete","canImport","canMaterialize","canRestore","canWrite"].some(k=>data[k]!==false))return false;
    if(["HOLD","NOT_PRESENT"].includes(data.status))return data.candidateReceiptSha256===null&&data.summary===null;
    const s=data.summary;
    const bounded=(n,max)=>Number.isInteger(n)&&n>=0&&n<=max;
    return data.status==="VERIFIED_IMPORT_REVIEW"&&data.candidateReceiptSha256===request.expectedCandidateReceiptSha256
        &&!!s&&Object.keys(s).sort().join(",")==="assetBytes,assets,folders,notes,references,snapshotBytes,snapshotSha256,sourceSchema"
        &&bounded(s.notes,100)&&bounded(s.folders,100)&&bounded(s.assets,64)&&bounded(s.assetBytes,16777216)
        &&bounded(s.references,64)&&bounded(s.sourceSchema,4)&&bounded(s.snapshotBytes,33554432)&&s.snapshotBytes>0
        &&/^[0-9a-f]{64}$/.test(s.snapshotSha256);
}
