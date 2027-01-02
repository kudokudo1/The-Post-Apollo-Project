pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "ApolloHubNotesPolicy.js" as NotesPolicy
import "NotesRecoveryStatusPolicy.js" as RecoveryStatusPolicy

// B8 local quick notes. Deliberate user actions only. This is not The Study
// or a Forest ingestion service; nothing runs in the background.
Scope {
    id: notes

    readonly property string storagePath:
        Quickshell.dataDir + "/apollo-hub-notes-v1.json"
    // Observer bindings can resolve this singleton without reading notebook bytes.
    property string storageState: "unchecked"
    // Receipts describe only the existing admitted load operation. Saves,
    // recovery views and attachment requests cannot complete this artwork.
    readonly property bool reloadAvailable: storageState!=="saving" && !authority.busy
    property var reloadLifecycle: ({phase:"idle",progress:-1,request:0})
    function finishReloadRead(phase) {
        if (reloadLifecycle.phase==="running")
            reloadLifecycle={phase:phase,progress:-1,request:reloadLifecycle.request};
    }
    property bool consumerRefreshPending: false
    function requestConsumerRefresh() {
        if (storageState === "loading")
            return; // A canonical load already in flight is sufficient.
        consumerRefreshPending = true;
        Qt.callLater(flushConsumerRefresh);
    }
    function flushConsumerRefresh() {
        if (!consumerRefreshPending || authority.busy || storageState === "saving")
            return;
        consumerRefreshPending = false;
        reloadFromDisk();
    }
    property string errorCode: ""
    property string lastRejection: ""
    readonly property int maxBodyLength: NotesPolicy.MAX_BODY_LENGTH
    property var document: NotesPolicy.emptyDocument()
    property var pendingDocument: null
    property string sourceHash: ""

    // Explicit status-only observation via the existing one-flight owner.
    // A loaded reviewed source is required; opening Recovery must not
    // initialize, load or discover a notebook, backup or NAS path.
    property string recoveryStatusPendingHash: ""
    property var recoveryStatusEvidence: null
    property bool recoveryStatusUnconfirmed: false
    readonly property bool recoveryStatusBusy: recoveryStatusPendingHash!==""
    readonly property var recoveryStatus: recoveryStatusEvidence
    readonly property bool canCheckRecoveryStatus:
        !authority.busy && !recoveryStatusBusy && !captureReviewBusy && !destinationReviewBusy && !enrollmentBusy && !historyBusy && !recoveryPreviewBusy && !historyAuditBusy && !recoveryPlanBusy && !recoveryTargetBusy && !recoveryCopyReviewBusy && !recoveryCandidateReviewBusy
        && (storageState==="ready" || storageState==="empty")
        && /^(ABSENT|[0-9a-f]{64})$/.test(sourceHash)
    property string captureReviewPendingHash: ""
    property var captureReviewEvidence: null
    property bool captureReviewUnconfirmed: false
    readonly property bool captureReviewBusy:captureReviewPendingHash!==""
    readonly property var captureReview:captureReviewEvidence
    readonly property bool canReviewCaptureScope: canCheckRecoveryStatus&&!captureReviewBusy
    property string destinationPendingHash:""
    property var destinationEvidence:null
    property bool destinationUnconfirmed:false
    readonly property bool destinationReviewBusy:destinationPendingHash!==""
    readonly property var captureDestination:destinationEvidence
    readonly property bool canChooseCaptureDestination:canCheckRecoveryStatus
        && RecoveryStatusPolicy.validCaptureReview(captureReviewEvidence)
        && captureReviewEvidence.captureScopeStatus==="JSON_ASSET_SCOPE_REVIEWED"
    property string enrollmentPending:""
    property var enrollmentPlanEvidence:null
    property var enrollmentStatusEvidence:null
    property bool enrollmentUnconfirmed:false
    readonly property bool enrollmentBusy:enrollmentPending!==""
    readonly property bool canPrepareEnrollment:canCheckRecoveryStatus
        && RecoveryStatusPolicy.validDestinationReview(destinationEvidence,destinationEvidence?.path)
        && destinationEvidence.destinationStatus==="PC_LOCAL_DIRECTORY_REVIEWED"
        && !enrollmentUnconfirmed
        && (enrollmentStatusEvidence===null||enrollmentStatusEvidence.status==="NOT_ENROLLED")
    readonly property bool canConfirmEnrollment:canPrepareEnrollment&&enrollmentPlanEvidence!==null
    function requestEnrollmentStatus() {
        if(!canCheckRecoveryStatus)return false;
        clearHistoryAudit();
        clearRecoveryPreview();
        enrollmentPending="pc_enrollment_status";
        if(!authority.request(enrollmentPending,sourceHash,null)) {enrollmentPending="";return false;}
        return true;
    }
    function requestEnrollmentPlan() {
        if(!canPrepareEnrollment)return false;
        enrollmentPlanEvidence=null;
        enrollmentPending="pc_enrollment_prepare";
        const selected={path:destinationEvidence.path,directoryIdentity:destinationEvidence.directoryIdentity};
        if(!authority.request(enrollmentPending,sourceHash,selected)) {enrollmentPending="";return false;}
        return true;
    }
    function confirmEnrollment() {
        if(!canConfirmEnrollment)return false;
        const exact=enrollmentPlanEvidence;
        enrollmentPlanEvidence=null;
        enrollmentPending="pc_enrollment_confirm";
        if(!authority.request(enrollmentPending,sourceHash,{plan:exact.plan,planSha256:exact.planSha256,expectedReceiptSha256:exact.expectedReceiptSha256,confirmed:true})) {
            enrollmentPending="";enrollmentUnconfirmed=true;return false;
        }
        return true;
    }
    property string historyPending:""
    property var historyPlanEvidence:null
    property var historyEvidence:null
    property bool historyUnconfirmed:false
    readonly property bool historyBusy:historyPending!==""
    readonly property bool canCheckHistory:canCheckRecoveryStatus&&enrollmentStatusEvidence?.status==="ENROLLED"&&!enrollmentUnconfirmed
    readonly property bool canPrepareHistory:canCheckHistory&&!historyUnconfirmed
        && ["EMPTY","VERIFIED"].includes(historyEvidence?.status)
    readonly property bool canConfirmHistory:canPrepareHistory&&historyPlanEvidence!==null
    function requestHistoryStatus(sequence) {
        if(!canCheckHistory)return false;
        clearRecoveryPreview();
        historyPlanEvidence=null;
        historyPending="pc_history_status";
        if(!authority.request(historyPending,sourceHash,sequence)) {historyPending="";return false;}
        return true;
    }
    function requestHistoryPlan() {
        if(!canPrepareHistory)return false;
        clearRecoveryPreview();
        historyPlanEvidence=null;
        historyPending="pc_history_prepare";
        if(!authority.request(historyPending,sourceHash,enrollmentStatusEvidence.receiptSha256)) {historyPending="";return false;}
        return true;
    }
    function confirmHistoryCapture() {
        if(!canConfirmHistory)return false;
        clearHistoryAudit();
        clearRecoveryPreview();
        const exact=historyPlanEvidence;
        historyPlanEvidence=null;
        historyPending="pc_history_confirm";
        if(!authority.request(historyPending,sourceHash,{plan:exact.plan,planSha256:exact.planSha256,
                       expectedReceiptSha256:exact.expectedReceiptSha256,confirmed:true})) {
            historyPending="";historyUnconfirmed=true;return false;
        }
        return true;
    }
    property string recoveryPreviewPendingHash:""
    property var recoveryPreviewEvidence:null
    property bool recoveryPreviewUnconfirmed:false
    readonly property bool recoveryPreviewBusy:recoveryPreviewPendingHash!==""
    readonly property bool canPreviewRecovery:canCheckHistory&&!historyUnconfirmed&&historyEvidence?.status==="VERIFIED"
    function clearRecoveryPreview() {
        clearRecoveryPlan();
        recoveryPreviewEvidence=null;
        recoveryPreviewUnconfirmed=false;
    }
    function requestRecoveryPreview() {
        if(!canPreviewRecovery)return false;
        clearRecoveryPreview();
        recoveryPreviewPendingHash=sourceHash;
        const selection={generation:historyEvidence.generation,receiptSha256:historyEvidence.receiptSha256,
            enrollmentReceiptSha256:enrollmentStatusEvidence.receiptSha256};
        if(!authority.request("pc_recovery_preview",recoveryPreviewPendingHash,selection)) {
            recoveryPreviewPendingHash="";recoveryPreviewUnconfirmed=true;return false;
        }
        return true;
    }
    property bool historyAuditBusy:false
    property bool historyAuditHold:false
    property var historyAuditAnchor:null
    property var historyAuditNext:null
    property var historyAuditBatch:[]
    property var historyAuditVerifiedReceipts:({})
    property double historyAuditVerified:0
    property double historyAuditFailed:0
    property var historyAuditFirstFailed:null
    readonly property bool canStartHistoryAudit:canCheckHistory
    readonly property bool canContinueHistoryAudit:canStartHistoryAudit&&!historyAuditHold&&historyAuditAnchor!==null&&historyAuditNext!==null
    function clearHistoryAudit() {
        clearRecoveryPlan();
        historyAuditVerifiedReceipts=({});
        historyAuditHold=false;
        historyAuditAnchor=null;
        historyAuditNext=null;
        historyAuditBatch=[];
        historyAuditVerified=0;
        historyAuditFailed=0;
        historyAuditFirstFailed=null;
    }
    function requestHistoryAudit(restart) {
        if(restart===true) {
            if(!canStartHistoryAudit)return false;
            clearHistoryAudit();
        } else if(!canContinueHistoryAudit)return false;
        const request={enrollmentReceiptSha256:enrollmentStatusEvidence.receiptSha256,
            anchor:historyAuditAnchor,nextSequence:restart===true?1:historyAuditNext};
        historyAuditBusy=true;
        if(!authority.request("pc_history_audit",sourceHash,request)) {
            historyAuditBusy=false;historyAuditHold=true;return false;
        }
        return true;
    }
    property bool recoveryPlanBusy:false
    property bool recoveryPlanUnconfirmed:false
    property var recoveryPlanEvidence:null
    readonly property bool recoveryPlanEligible:!historyAuditHold&&historyAuditAnchor!==null
        &&historyEvidence?.status==="VERIFIED"&&!historyUnconfirmed
        &&historyAuditVerifiedReceipts[String(historyEvidence.sequence)]===historyEvidence.receiptSha256
        &&recoveryPreviewEvidence?.status==="VERIFIED_PREVIEW"
        &&recoveryPreviewEvidence.generation===historyEvidence.generation
        &&recoveryPreviewEvidence.receiptSha256===historyEvidence.receiptSha256
        &&recoveryPreviewEvidence.currentSourceHash===sourceHash
    readonly property bool canBuildRecoveryPlan:canCheckHistory&&recoveryPlanEligible
    function clearRecoveryPlan() {
        clearRecoveryTarget();
        recoveryPlanEvidence=null;
        recoveryPlanUnconfirmed=false;
    }
    function requestRecoveryPlan() {
        if(!canBuildRecoveryPlan)return false;
        clearRecoveryPlan();
        recoveryPlanBusy=true;
        const selection={generation:historyEvidence.generation,receiptSha256:historyEvidence.receiptSha256,
            enrollmentReceiptSha256:enrollmentStatusEvidence.receiptSha256,auditAnchor:historyAuditAnchor};
        if(!authority.request("pc_recovery_plan",sourceHash,selection)) {
            recoveryPlanBusy=false;recoveryPlanUnconfirmed=true;return false;
        }
        return true;
    }
    property string recoveryTargetPending:""
    property var recoveryTargetEvidence:null
    property bool recoveryTargetUnconfirmed:false
    readonly property bool recoveryTargetBusy:recoveryTargetPending!==""
    readonly property bool canReviewRecoveryTarget:canBuildRecoveryPlan&&recoveryPlanEvidence?.status==="VERIFIED_PLAN"
    function clearRecoveryTarget() {
        recoveryCopyReviewEvidence=null;recoveryCopyReviewHold=false;
        recoveryCandidateReviewEvidence=null;recoveryCandidateReviewHold=false;
        recoveryTargetEvidence=null;
        recoveryTargetUnconfirmed=false;
    }
    function chooseRecoveryTarget() {
        if(!canReviewRecoveryTarget)return false;
        clearRecoveryTarget();
        recoveryTargetPending=recoveryPlanEvidence.planSha256;
        if(!authority.requestRecoveryTargetPicker()) {
            recoveryTargetPending="";recoveryTargetUnconfirmed=true;return false;
        }
        return true;
    }
    property bool recoveryCopyReviewBusy:false
    property bool recoveryCopyReviewHold:false
    property var recoveryCopyReviewEvidence:null
    property bool recoveryCandidateReviewBusy:false
    property bool recoveryCandidateReviewHold:false
    property var recoveryCandidateReviewEvidence:null
    readonly property bool canAcknowledgeCopyReview:canReviewRecoveryTarget&&recoveryTargetEvidence?.status==="VERIFIED_TARGET"
    readonly property bool canCheckDetachedCandidate:canReviewRecoveryTarget&&["VERIFIED_TARGET","EXISTING_TARGET"].includes(recoveryTargetEvidence?.status)
    function acknowledgeCopyReview() {
        if(!canAcknowledgeCopyReview)return false;
        recoveryCopyReviewEvidence=null;recoveryCopyReviewHold=false;
        const p=recoveryPlanEvidence.plan,t=recoveryTargetEvidence;
        const selection={generation:p.generation,receiptSha256:p.receiptSha256,
            enrollmentReceiptSha256:p.enrollmentReceiptSha256,auditAnchor:p.auditAnchor};
        recoveryCopyReviewBusy=true;
        if(!authority.request("pc_recovery_copy_review",sourceHash,{selection:selection,planSha256:recoveryPlanEvidence.planSha256,
            target:t.target,targetSha256:t.targetSha256,expectedCandidateReceiptSha256:t.expectedCandidateReceiptSha256,acknowledged:true})) {
            recoveryCopyReviewBusy=false;recoveryCopyReviewHold=true;return false;
        }
        return true;
    }
    function checkDetachedCandidate() {
        if(!canCheckDetachedCandidate)return false;
        recoveryCandidateReviewEvidence=null;recoveryCandidateReviewHold=false;
        const t=recoveryTargetEvidence;
        recoveryCandidateReviewBusy=true;
        if(!authority.request("pc_recovery_candidate_status",sourceHash,{target:t.target,targetSha256:t.targetSha256,
            expectedCandidateReceiptSha256:t.expectedCandidateReceiptSha256})) {
            recoveryCandidateReviewBusy=false;recoveryCandidateReviewHold=true;return false;
        }
        return true;
    }
    function clearDestinationObservation() {
        enrollmentPlanEvidence=null;
        historyPlanEvidence=null;
        clearRecoveryPreview();
        destinationEvidence=null;
        destinationUnconfirmed=false;
    }
    function clearCaptureReviewObservation() {
        captureReviewEvidence=null;
        captureReviewUnconfirmed=false;
        clearDestinationObservation();
    }
    function requestCaptureDestination() {
        if(!canChooseCaptureDestination) return false;
        clearDestinationObservation();
        destinationPendingHash=sourceHash;
        if(!authority.requestDestinationPicker()) {
            destinationPendingHash="";
            destinationUnconfirmed=true;
            return false;
        }
        return true;
    }
    function clearRecoveryStatusObservation() {
        recoveryStatusEvidence=null;
        recoveryStatusUnconfirmed=false;
        clearCaptureReviewObservation();
    }
    function requestCaptureScopeReview() {
        if(!canReviewCaptureScope) return false;
        clearCaptureReviewObservation();
        captureReviewPendingHash=sourceHash;
        if(!authority.request("capture_scope_review",captureReviewPendingHash,null)) {
            captureReviewPendingHash="";
            captureReviewUnconfirmed=true;
            return false;
        }
        return true;
    }
    onSourceHashChanged: clearRecoveryStatusObservation()
    onStorageStateChanged: if (storageState!=="ready" && storageState!=="empty")
        clearRecoveryStatusObservation()
    function requestRecoveryStatusCheck() {
        if (!canCheckRecoveryStatus) return false;
        recoveryStatusEvidence=null;
        recoveryStatusUnconfirmed=false;
        recoveryStatusPendingHash=sourceHash;
        if (!authority.request("recovery_status",recoveryStatusPendingHash,null)) {
            recoveryStatusPendingHash="";
            recoveryStatusUnconfirmed=true;
            return false;
        }
        return true;
    }

    // Production activation requires recovery and mandatory reference validation.
    readonly property bool attachmentProductionReleased: true
    property string loadedAttachmentPolicy: ""
    readonly property bool attachmentImportReady: attachmentProductionReleased && loadedAttachmentPolicy==="strict" && (storageState==="ready" || storageState==="empty")
    // Separate disabled candidate gate; activation must not depend on image import.
    readonly property bool attachmentActivationReady: attachmentProductionReleased && loadedAttachmentPolicy==="legacy" && (storageState==="ready" || storageState==="empty")
    signal attachmentActivationResult(string operation,var receipt,string error)
    function requestActivationInspection() {
        if (!attachmentActivationReady || authority.busy || (storageState!=="ready" && storageState!=="empty")) return false;
        return authority.request("attachment_preflight",sourceHash,null);
    }
    function requestActivationBackup(review) {
        if (!attachmentActivationReady || authority.busy || (storageState!=="ready" && storageState!=="empty") ||
                !review || review.sourceHash!==sourceHash || review.attachmentPolicy!=="legacy") return false;
        return authority.request("attachment_backup",sourceHash,null);
    }
    function requestReviewedActivation(receipt) {
        if (!attachmentActivationReady || authority.busy || (storageState!=="ready" && storageState!=="empty") ||
                !receipt || receipt.sourceHash!==sourceHash || typeof receipt.backupHash!=="string" ||
                !/^[0-9a-f]{64}$/.test(receipt.backupHash)) return false;
        return authority.request("attachment_activate",sourceHash,receipt.backupHash);
    }
    signal attachmentRecoveryResult(string operation,var receipt,string error)
    readonly property bool attachmentRecoveryReady: attachmentImportReady
    function requestRecoveryInspection() {
        if (!attachmentRecoveryReady || authority.busy || (storageState!=="ready" && storageState!=="empty")) return false;
        return authority.request("attachment_inspect",sourceHash,null);
    }
    function requestReviewedRecovery(review) {
        if (!attachmentRecoveryReady || authority.busy || (storageState!=="ready" && storageState!=="empty") || !review || review.sourceHash!==sourceHash || !/^[0-9a-f]{64}$/.test(review.reviewHash) || !Number.isInteger(review.stages) || review.stages<1 || review.stages>128) return false;
        return authority.request("attachment_recover",sourceHash,review.reviewHash);
    }
    signal attachmentImported(var receipt,string error)
    signal attachmentResolved(string ref,var receipt,string error)
    property string resolvingAttachment: ""
    readonly property bool attachmentBusy: authority.busy
    function requestAttachmentRead(ref) {
        if (!attachmentImportReady || authority.busy || (storageState!=="ready" && storageState!=="empty") || typeof ref!=="string" || !/^asset:[0-9a-f]{64}\.(png|svg)$/.test(ref)) return false;
        resolvingAttachment=ref;
        if (!authority.request("attachment_resolve",null,ref)) {resolvingAttachment="";return false;}
        return true;
    }
    function requestAttachment(url) {
        if (!attachmentImportReady || authority.busy || (storageState!=="ready" && storageState!=="empty")) return false;
        return authority.request("attachment_select",sourceHash,url);
    }

    readonly property var snapshot:
        NotesPolicy.displayList(storageState,document,errorCode)

    // Operator-only metadata projection of the loaded saved document.
    // No reload, acquisition or release is requested by this function.
    property int aiScopeCheckSerial: 0
    property int aiScopeCheckId: 0
    readonly property bool aiScopeCheckBusy: aiScopeCheckId !== 0
    signal aiScopeChecked(int requestId, bool confirmed)
    function aiSelection() {
        // The local scope check holds the same writer lock but does not mutate
        // the loaded document; preserve its selection while that check runs.
        return NotesPolicy.aiSelection(storageState,document,sourceHash,authority.busy && !aiScopeCheckBusy);
    }
    function requestAiScopeCheck(review) {
        if (authority.busy || aiScopeCheckBusy || aiScopeCheckSerial>=2147483647
                || !review || review.reviewOnly!==true || review.grantsEnabled!==false
                || review.externalReleaseEnabled!==false || review.operation!=="notes.read")
            return 0;
        const selection=aiSelection();
        if (!selection || review.sourceHash!==selection.sourceHash
                || !selection.notes.some(n=>n.id===review.note && n.revision===review.revision && n.title===review.title)
                || !Array.isArray(review.fields) || review.fields.length<1 || review.fields.length>4)
            return 0;
        const fields=["id","title","revision","body"].filter(f=>review.fields.includes(f));
        if (fields.length!==review.fields.length || !fields.every((f,i)=>f===review.fields[i]))
            return 0;
        aiScopeCheckId=++aiScopeCheckSerial;
        if (!authority.request("ai_scope_check",selection.sourceHash,
                {note:review.note,revision:review.revision,fields:fields})) {
            aiScopeCheckId=0;
            return 0;
        }
        return aiScopeCheckId;
    }

    // The caller reads a detached copy (not the backing document) when
    // opening a note editor and passes its revision back on explicit SAVE.
    function searchNotes(query) {
        return NotesPolicy.search(storageState,document,query);
    }

    function searchFavorites(query) {
        return NotesPolicy.search(storageState,document,query,true);
    }
    function saveNoteMetadata(id, revision, tags, favorite) {
        return stage(NotesPolicy.setNoteMetadata(document,id,revision,tags,favorite,Date.now()));
    }

    function saveNoteLinks(id, revision, links) {
        return stage(NotesPolicy.setNoteLinks(document,id,revision,links,Date.now()));
    }

    function getNote(id) {
        return NotesPolicy.detail(storageState,document,id);
    }

    function acceptLoaded(raw) {
        if (storageState === "saving")
            return;
        const loaded=NotesPolicy.parse(raw);
        if (!loaded.ok) {
            document=NotesPolicy.emptyDocument();
            storageState=loaded.reason === "UNSUPPORTED_VERSION"
                         ? "unsupported" : "error";
            errorCode=loaded.reason;
            return;
        }
        document=loaded.document;
        storageState=document.notes.length ? "ready" : "empty";
        errorCode="";
    }

    function reloadFromDisk() {
        if (storageState === "saving" || authority.busy)
            return false;
        loadedAttachmentPolicy="";
        reloadLifecycle={phase:"running",progress:-1,request:reloadLifecycle.request+1};
        storageState="loading";
        errorCode="";
        if (!authority.request("load",null,null)) {
            storageState="error";errorCode="FILE_LOAD_FAILED";finishReloadRead("failure");return false;
        }
        return true;
    }

    function stage(result) {
        if (authority.busy) return false;
        if (storageState !== "ready" && storageState !== "empty")
            return false;
        if (!result || result.ok !== true) {
            lastRejection = result && result.reason ? result.reason : "INVALID_REQUEST";
            return false;
        }
        const raw = NotesPolicy.serialize(result.document);
        if (raw === null) {
            lastRejection = "NOTEBOOK_CAPACITY";
            return false;
        }
        lastRejection = "";
        pendingDocument=result.document;
        storageState="saving";
        errorCode="";
        // The process owns the lock, checks the exact previous source hash,
        // performs the atomic replacement and verifies readback before reply.
        if (!authority.request("save",sourceHash,raw)) {
            pendingDocument=null;storageState="error";errorCode="FILE_SAVE_FAILED";return false;
        }
        return true;
    }

    function createNote(title, body) {
        return stage(NotesPolicy.create(document,title,body,Date.now()));
    }

    function createNoteInFolder(title, body, folderId) {
        return stage(NotesPolicy.create(document,title,body,Date.now(),folderId));
    }
    function createFolder(parentId, name) {
        return stage(NotesPolicy.createFolder(document,parentId,name));
    }
    function renameFolder(id, revision, name) {
        return stage(NotesPolicy.renameFolder(document,id,revision,name));
    }
    function deleteFolder(id, revision, confirmed) {
        return stage(NotesPolicy.removeFolder(document,id,revision,confirmed));
    }
    function moveNote(id, revision, folderId) {
        return stage(NotesPolicy.moveNote(document,id,revision,folderId,Date.now()));
    }

    function saveNote(id, expectedRevision, title, body) {
        return stage(NotesPolicy.update(
            document,id,expectedRevision,title,body,Date.now()));
    }

    function deleteNote(id, expectedRevision, confirmed) {
        return stage(NotesPolicy.remove(
            document,id,expectedRevision,confirmed));
    }

    onAttachmentBusyChanged: {
        if (!attachmentBusy && consumerRefreshPending) Qt.callLater(flushConsumerRefresh);
    }

    NotesJsonWriterBridge {
        id: authority
        dataDirectory: Quickshell.dataDir
        attachmentCandidateEnabled: notes.attachmentImportReady
        activationCandidateEnabled: notes.attachmentActivationReady
        onCompleted: function(operation,data,error) {
            if(operation==="recovery_target_pick") {
                const digest=notes.recoveryTargetPending;
                if(digest===""||digest!==notes.recoveryPlanEvidence?.planSha256) {
                    notes.recoveryTargetPending="";return;
                }
                if(error==="PICK_CANCELLED") {notes.recoveryTargetPending="";return;}
                if(error!==""||!RecoveryStatusPolicy.validPickerResult(data)) {
                    notes.recoveryTargetPending="";notes.recoveryTargetUnconfirmed=true;return;
                }
                const path=data.folder;
                Qt.callLater(()=>{
                    if(notes.recoveryTargetPending!==digest||notes.recoveryPlanEvidence?.planSha256!==digest) {
                        notes.recoveryTargetPending="";return;
                    }
                    const plan=notes.recoveryPlanEvidence.plan;
                    const selection={generation:plan.generation,receiptSha256:plan.receiptSha256,
                        enrollmentReceiptSha256:plan.enrollmentReceiptSha256,auditAnchor:plan.auditAnchor};
                    if(!authority.request("pc_recovery_target_review",notes.sourceHash,{selection:selection,planSha256:digest,path:path})) {
                        notes.recoveryTargetPending="";notes.recoveryTargetUnconfirmed=true;
                    }
                });
                return;
            }
            if(operation==="pc_recovery_copy_review") {
                if(!notes.recoveryCopyReviewBusy)return;
                notes.recoveryCopyReviewBusy=false;
                if(error!==""||data?.status!=="REVIEW_ACKNOWLEDGED"||
                    data.review.targetSha256!==notes.recoveryTargetEvidence?.targetSha256) {
                    notes.recoveryCopyReviewHold=true;return;
                }
                notes.recoveryCopyReviewEvidence=data;
                return;
            }
            if(operation==="pc_recovery_candidate_status") {
                if(!notes.recoveryCandidateReviewBusy)return;
                notes.recoveryCandidateReviewBusy=false;
                if(error!==""||!["NOT_PRESENT","VERIFIED_IMPORT_REVIEW"].includes(data?.status)) {
                    notes.recoveryCandidateReviewHold=true;return;
                }
                notes.recoveryCandidateReviewEvidence=data;
                return;
            }
            if(operation==="pc_recovery_target_review") {
                const digest=notes.recoveryTargetPending;
                notes.recoveryTargetPending="";
                if(digest===""||digest!==notes.recoveryPlanEvidence?.planSha256)return;
                if(error!==""||!["VERIFIED_TARGET","EXISTING_TARGET"].includes(data?.status)||data.target.planSha256!==digest) {
                    notes.recoveryTargetUnconfirmed=true;return;
                }
                notes.recoveryTargetEvidence=data;
                return;
            }
            if(operation==="pc_recovery_plan") {
                if(!notes.recoveryPlanBusy)return;
                notes.recoveryPlanBusy=false;
                if(error!==""||data?.status!=="VERIFIED_PLAN"||!notes.recoveryPlanEligible||
                    data.plan.current.sourceHash!==notes.sourceHash||data.plan.generation!==notes.historyEvidence?.generation||
                    data.plan.receiptSha256!==notes.historyEvidence?.receiptSha256) {
                    notes.recoveryPlanUnconfirmed=true;
                    return;
                }
                notes.recoveryPlanEvidence=data;
                return;
            }
            if(operation==="pc_history_audit") {
                if(!notes.historyAuditBusy)return;
                notes.historyAuditBusy=false;
                if(error!==""||!data||data.status==="HOLD") {
                    notes.historyAuditHold=true;
                    notes.historyAuditVerifiedReceipts=({});
                    notes.clearRecoveryPlan();
                    notes.historyAuditBatch=[];
                    return;
                }
                notes.historyAuditAnchor=data.anchor;
                notes.historyAuditNext=data.nextSequence;
                notes.historyAuditBatch=data.results;
                const verified=Object.assign({},notes.historyAuditVerifiedReceipts);
                for(const r of data.results) {
                    if(r.status==="VERIFIED") {
                        notes.historyAuditVerified++;
                        verified[String(r.sequence)]=r.receiptSha256;
                    }
                    else {
                        notes.historyAuditFailed++;
                        if(notes.historyAuditFirstFailed===null)notes.historyAuditFirstFailed=r.sequence;
                    }
                }
                notes.historyAuditVerifiedReceipts=verified;
                return;
            }
            if(operation==="pc_recovery_preview") {
                const reviewed=notes.recoveryPreviewPendingHash;
                notes.recoveryPreviewPendingHash="";
                if(reviewed===""||reviewed!==notes.sourceHash)return;
                if(error!==""||data?.status!=="VERIFIED_PREVIEW"||
                    data.generation!==notes.historyEvidence?.generation||data.receiptSha256!==notes.historyEvidence?.receiptSha256) {
                    notes.recoveryPreviewUnconfirmed=true;
                    return;
                }
                notes.recoveryPreviewEvidence=data;
                return;
            }
            if(["pc_history_prepare","pc_history_confirm","pc_history_status"].includes(operation)) {
                if(notes.historyPending!==operation)return;
                notes.historyPending="";
                if(error!=="") {notes.historyUnconfirmed=true;notes.historyPlanEvidence=null;return;}
                if(operation==="pc_history_prepare") {
                    if(data.plan.sourceHash===notes.sourceHash&&data.plan.path===notes.enrollmentStatusEvidence?.path)
                        notes.historyPlanEvidence=data;
                } else {
                    notes.historyEvidence=data;
                    notes.historyUnconfirmed=data.status==="HOLD";
                    notes.historyPlanEvidence=null;
                }
                return;
            }
            if(["pc_enrollment_prepare","pc_enrollment_confirm","pc_enrollment_status"].includes(operation)) {
                if(notes.enrollmentPending!==operation)return;
                notes.enrollmentPending="";
                if(error!=="") {
                    notes.enrollmentUnconfirmed=true;
                    notes.enrollmentPlanEvidence=null;
                    return;
                }
                if(operation==="pc_enrollment_prepare") {
                    if(data.plan.sourceHash===notes.sourceHash&&data.plan.directory.path===notes.destinationEvidence?.path)
                        notes.enrollmentPlanEvidence=data;
                } else {
                    notes.enrollmentStatusEvidence=data;
                    notes.historyPlanEvidence=null;
                    notes.historyEvidence=null;
                    notes.historyUnconfirmed=false;
                    notes.enrollmentUnconfirmed=data.status==="HOLD";
                    notes.enrollmentPlanEvidence=null;
                }
                return;
            }
            if (operation==="recovery_status") {
                const reviewed=notes.recoveryStatusPendingHash;
                notes.recoveryStatusPendingHash="";
                if (reviewed==="" || reviewed!==notes.sourceHash
                        || (notes.storageState!=="ready" && notes.storageState!=="empty"))
                    return;
                if (error==="" && RecoveryStatusPolicy.valid(data)) {
                    notes.recoveryStatusEvidence=data;
                    if(data.sourceStatus==="SOURCE_CHANGED") notes.clearCaptureReviewObservation();
                } else notes.recoveryStatusUnconfirmed=true;
                return;
            }
            if(operation==="capture_destination_pick") {
                const reviewed=notes.destinationPendingHash;
                if(reviewed===""||reviewed!==notes.sourceHash||
                        (notes.storageState!=="ready"&&notes.storageState!=="empty")) {
                    notes.destinationPendingHash="";
                    return;
                }
                if(error==="PICK_CANCELLED") {notes.destinationPendingHash="";return;}
                if(error!==""||!RecoveryStatusPolicy.validPickerResult(data)) {
                    notes.destinationPendingHash="";
                    notes.destinationUnconfirmed=true;
                    return;
                }
                // Let the chooser Process retire before reusing the same
                // one-flight bridge. Keep the original reviewed source.
                const path=data.folder;
                Qt.callLater(()=>{
                    if(notes.destinationPendingHash!==reviewed||notes.sourceHash!==reviewed||
                            (notes.storageState!=="ready"&&notes.storageState!=="empty")) {
                        notes.destinationPendingHash="";
                        return;
                    }
                    if(!authority.request("capture_destination_review",reviewed,path)) {
                        notes.destinationPendingHash="";
                        notes.destinationUnconfirmed=true;
                    }
                });
                return;
            }
            if(operation==="capture_destination_review") {
                const reviewed=notes.destinationPendingHash;
                notes.destinationPendingHash="";
                if(reviewed===""||reviewed!==notes.sourceHash||
                        (notes.storageState!=="ready"&&notes.storageState!=="empty")) return;
                // The bridge matched any successful directory to its exact
                // picker path and a rechecked current capture scope.
                if(error===""&&data&&RecoveryStatusPolicy.validCaptureReview(data.scope)) {
                    notes.destinationEvidence=data;
                    notes.captureReviewEvidence=data.scope;
                    if(data.scope.sourceStatus==="SOURCE_CHANGED") {
                        notes.recoveryStatusEvidence=null;
                        notes.recoveryStatusUnconfirmed=false;
                    }
                } else notes.destinationUnconfirmed=true;
                return;
            }
            if (operation==="capture_scope_review") {
                const reviewed=notes.captureReviewPendingHash;
                notes.captureReviewPendingHash="";
                if(reviewed===""||reviewed!==notes.sourceHash||
                        (notes.storageState!=="ready"&&notes.storageState!=="empty")) return;
                if(error===""&&RecoveryStatusPolicy.validCaptureReview(data)) {
                    notes.captureReviewEvidence=data;
                    if(data.sourceStatus==="SOURCE_CHANGED") {
                        notes.recoveryStatusEvidence=null;
                        notes.recoveryStatusUnconfirmed=false;
                    }
                } else notes.captureReviewUnconfirmed=true;
                return;
            }
            if (operation==="ai_scope_check") {
                const id=notes.aiScopeCheckId;
                notes.aiScopeCheckId=0;
                if (id!==0) notes.aiScopeChecked(id,error==="" && !!data && notes.storageState==="ready" && data.sourceHash===notes.sourceHash);
                return;
            }
            if (["attachment_preflight","attachment_backup","attachment_activate"].includes(operation)) {
                if (operation==="attachment_activate") notes.loadedAttachmentPolicy="";
                notes.attachmentActivationResult(operation,data,error);
                return;
            }
            if (operation==="attachment_inspect" || operation==="attachment_recover") {
                notes.attachmentRecoveryResult(operation,data,error);
                return;
            }
            if (operation==="attachment_resolve") {
                const ref=notes.resolvingAttachment;
                notes.resolvingAttachment="";
                notes.attachmentResolved(ref,data,error);
                return;
            }
            if (operation==="attachment_select") {
                notes.attachmentImported(data,error);
                return;
            }
            if (operation==="load") {
                if (notes.storageState!=="loading") return;
                if (error!=="" || !data) {
                    notes.sourceHash="";
                    notes.storageState="error";
                    notes.errorCode=error||"FILE_LOAD_FAILED";
                    notes.finishReloadRead("failure");
                    return;
                }
                notes.loadedAttachmentPolicy=data.attachmentPolicy;
                notes.sourceHash=data.sourceHash;
                if (data.source===null) {
                    notes.document=NotesPolicy.emptyDocument();
                    notes.storageState="empty";
                    notes.errorCode="";
                } else notes.acceptLoaded(data.source);
                notes.finishReloadRead(notes.storageState==="ready" || notes.storageState==="empty"?"success":"failure");
                return;
            }
            if (operation!=="save" || notes.storageState!=="saving" || !notes.pendingDocument) return;
            if (error!=="" || !data) {
                notes.pendingDocument=null;
                notes.loadedAttachmentPolicy="";
                notes.sourceHash="";
                notes.storageState="error";
                notes.errorCode=error||"FILE_SAVE_FAILED";
                return;
            }
            notes.sourceHash=data.sourceHash;
            notes.document=notes.pendingDocument;
            notes.pendingDocument=null;
            notes.storageState=notes.document.notes.length?"ready":"empty";
            notes.errorCode="";
        }
    }
}
