import QtQuick
import "../../components"
import "../../services/hub/NotesRecoveryStatusPolicy.js" as NotesRecoveryPolicy

// Status-only section of existing Tasks/Notes SYNC > RECOVERY.
// The injected owner already owns its data path and writer Process.
Column {
    id: notesRecovery
    objectName: "notesOwnerRecoverySection"
    property var notesStore: null
    property var scrollWheel: null
    spacing: 5
    readonly property bool busy: !!notesStore && notesStore.recoveryStatusBusy === true
    readonly property bool canCheck: !!notesStore && notesStore.canCheckRecoveryStatus === true
    readonly property var report: NotesRecoveryPolicy.view(
        notesStore ? notesStore.recoveryStatus : null,
        canCheck, busy, !!notesStore && notesStore.recoveryStatusUnconfirmed === true)

    readonly property bool captureBusy: !!notesStore && notesStore.captureReviewBusy===true
    property bool enrollmentPlanOpen:false
    readonly property var enrollmentPlan:NotesRecoveryPolicy.enrollmentPlanView(notesStore?notesStore.captureDestination:null)
    onEnrollmentPlanChanged:if(!enrollmentPlan.available)enrollmentPlanOpen=false
    readonly property bool destinationBusy:!!notesStore&&notesStore.destinationReviewBusy===true
    readonly property var destinationReport:NotesRecoveryPolicy.destinationView(
        notesStore?notesStore.captureDestination:null,!!notesStore&&notesStore.canChooseCaptureDestination===true,
        destinationBusy,!!notesStore&&notesStore.destinationUnconfirmed===true)
    readonly property var captureReport: NotesRecoveryPolicy.captureView(
        notesStore ? notesStore.captureReview : null,
        !!notesStore && notesStore.canReviewCaptureScope===true, captureBusy,
        !!notesStore && notesStore.captureReviewUnconfirmed===true)

    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.magenta
        font.pixelSize: 11
        font.bold: true
        text: "NOTES // OWNER RECOVERY STATUS"
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        objectName: "notesRecoverySourceLabel"
        width: parent.width
        height: implicitHeight
        color: Colors.cyan
        font.pixelSize: 10
        text: notesRecovery.report.sourceLabel
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.white
        font.pixelSize: 10
        text: notesRecovery.report.explanation
        wrapMode: Text.WordWrap
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName: "checkNotesRecoveryStatus"
        width: Math.min(parent.width, 210)
        height: 32
        accentColor: Colors.cyan
        labelPixelSize: 10
        label: notesRecovery.busy ? "CHECKING NOTES..." : "CHECK NOTES STATUS"
        available: notesRecovery.report.canCheck
        onLeftClicked: if (notesRecovery.report.canCheck)
            notesRecovery.notesStore.requestRecoveryStatusCheck()
    }
    TaskGlowText {
        objectName: "notesCaptureScopeLabel"
        width: parent.width
        height: implicitHeight
        color: Colors.cyan
        font.pixelSize: 10
        text: notesRecovery.captureReport.label
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.white
        font.pixelSize: 10
        text: notesRecovery.captureReport.explanation
        wrapMode: Text.WordWrap
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName: "reviewNotesCaptureScope"
        width: Math.min(parent.width, 210)
        height: 32
        accentColor: Colors.cyan
        labelPixelSize: 10
        label: notesRecovery.captureBusy ? "REVIEWING SCOPE..." : "REVIEW CAPTURE SCOPE"
        available: notesRecovery.captureReport.canReview
        onLeftClicked: if(notesRecovery.captureReport.canReview)
            notesRecovery.notesStore.requestCaptureScopeReview()
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.orange
        font.pixelSize: 10
        text: notesRecovery.destinationReport.label
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        objectName:"notesCaptureDestinationDetail"
        width:parent.width;height:implicitHeight;color:Colors.white;font.pixelSize:10
        text:notesRecovery.destinationReport.detail;wrapMode:Text.WordWrap
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"chooseNotesCaptureDestination"
        width:Math.min(parent.width,210);height:32;accentColor:Colors.cyan;labelPixelSize:10
        label:notesRecovery.destinationBusy?"CHOOSING / REVIEWING...":"CHOOSE PC DESTINATION"
        available:notesRecovery.destinationReport.canChoose
        onLeftClicked:if(notesRecovery.destinationReport.canChoose)
            notesRecovery.notesStore.requestCaptureDestination()
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"reviewNotesEnrollmentPlan"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.destinationReport.canReviewEnrollment
        accentColor:Colors.orange;labelPixelSize:10
        label:notesRecovery.enrollmentPlanOpen?"CLOSE ENROLLMENT PLAN":"REVIEW ENROLLMENT PLAN"
        available:visible
        onLeftClicked:if(available) notesRecovery.enrollmentPlanOpen=!notesRecovery.enrollmentPlanOpen
    }
    Column {
        objectName:"notesEnrollmentPlanReview"
        width:parent.width;spacing:3
        visible:notesRecovery.enrollmentPlanOpen&&notesRecovery.enrollmentPlan.available
        Repeater {
            model:[notesRecovery.enrollmentPlan.label,notesRecovery.enrollmentPlan.marker,
                   notesRecovery.enrollmentPlan.receipt,notesRecovery.enrollmentPlan.retention,
                   notesRecovery.enrollmentPlan.boundary]
            TaskGlowText {
                required property string modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
                text:modelData;wrapMode:Text.WordWrap
            }
        }
    }
    TaskGlowText {
        objectName:"notesEnrollmentStatus"
        width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
        wrapMode:Text.WordWrap
        text:notesRecovery.notesStore?.enrollmentUnconfirmed?"PC CUSTODY // HOLD; CHECK STATUS"
            :notesRecovery.notesStore?.enrollmentStatusEvidence?.status==="ENROLLED"
                ?"PC CUSTODY // ENROLLED // "+notesRecovery.notesStore.enrollmentStatusEvidence.path+" // NO BACKUP SAVED"
                :notesRecovery.notesStore?.enrollmentStatusEvidence?.status==="NOT_ENROLLED"?"PC CUSTODY // NOT ENROLLED"
                :"PC CUSTODY // CHECK STATUS"
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"checkNotesEnrollmentStatus"
        width:Math.min(parent.width,210);height:32;accentColor:Colors.cyan;labelPixelSize:10
        label:"CHECK PC CUSTODY"
        available:notesRecovery.notesStore?.canCheckRecoveryStatus===true
        onLeftClicked:if(available)notesRecovery.notesStore.requestEnrollmentStatus()
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"prepareExactNotesEnrollment"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.enrollmentPlanOpen&&notesRecovery.notesStore?.canPrepareEnrollment===true
        accentColor:Colors.orange;labelPixelSize:10
        label:"PREPARE EXACT ENROLLMENT"
        available:visible
        onLeftClicked:if(available)notesRecovery.notesStore.requestEnrollmentPlan()
    }
    TaskGlowText {
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10
        wrapMode:Text.WordWrap
        visible:notesRecovery.enrollmentPlanOpen&&notesRecovery.notesStore?.canConfirmEnrollment===true
        text:visible?"Confirm one private marker + owner receipt in "+notesRecovery.notesStore.enrollmentPlanEvidence.plan.directory.path
            +". Append only. No backup data, deletion, restore or NAS.":""
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"confirmExactNotesEnrollment"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.enrollmentPlanOpen&&notesRecovery.notesStore?.canConfirmEnrollment===true
        accentColor:Colors.orange;labelPixelSize:10
        label:"CONFIRM PC ENROLLMENT"
        available:visible
        onLeftClicked:if(available)notesRecovery.notesStore.confirmEnrollment()
    }
    TaskGlowText {
        objectName:"notesHistoryStatus"
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10
        visible:notesRecovery.notesStore?.enrollmentStatusEvidence?.status==="ENROLLED"
        wrapMode:Text.WordWrap
        text:notesRecovery.notesStore?.historyUnconfirmed?"PC HISTORY // HOLD; CHECK HISTORY"
            :notesRecovery.notesStore?.historyEvidence?.status==="VERIFIED"
                ?"PC HISTORY // GENERATION "+notesRecovery.notesStore.historyEvidence.sequence+" OF "+notesRecovery.notesStore.historyEvidence.count
                    +" // EXACT ARTIFACT VERIFIED // "+notesRecovery.notesStore.historyEvidence.snapshotBytes+" BYTES"
                :notesRecovery.notesStore?.historyEvidence?.status==="EMPTY"?"PC HISTORY // EMPTY"
                :"PC HISTORY // CHECK HISTORY"
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"checkNotesHistory"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.enrollmentStatusEvidence?.status==="ENROLLED"
        accentColor:Colors.cyan;labelPixelSize:10;label:"CHECK PC HISTORY"
        available:visible&&notesRecovery.notesStore?.canCheckHistory===true
        onLeftClicked:if(available)notesRecovery.notesStore.requestHistoryStatus(null)
    }
    Row {
        visible:notesRecovery.notesStore?.historyEvidence?.status==="VERIFIED"&&!notesRecovery.notesStore?.historyUnconfirmed
        height:visible?32:0;spacing:5
        ActionButton {
            onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
            objectName:"previousNotesGeneration"
            width:100;height:32;accentColor:Colors.cyan;labelPixelSize:10;label:"PREVIOUS"
            available:notesRecovery.notesStore?.canCheckHistory===true&&notesRecovery.notesStore.historyEvidence?.sequence>1
            onLeftClicked:if(available)notesRecovery.notesStore.requestHistoryStatus(notesRecovery.notesStore.historyEvidence.sequence-1)
        }
        ActionButton {
            onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
            objectName:"nextNotesGeneration"
            width:100;height:32;accentColor:Colors.cyan;labelPixelSize:10;label:"NEXT"
            available:notesRecovery.notesStore?.canCheckHistory===true&&notesRecovery.notesStore.historyEvidence?.sequence<notesRecovery.notesStore.historyEvidence?.count
            onLeftClicked:if(available)notesRecovery.notesStore.requestHistoryStatus(notesRecovery.notesStore.historyEvidence.sequence+1)
        }
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"prepareNotesHistory"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.canPrepareHistory===true
        accentColor:Colors.orange;labelPixelSize:10;label:"PREPARE BACKUP GENERATION"
        available:visible
        onLeftClicked:if(available)notesRecovery.notesStore.requestHistoryPlan()
    }
    TaskGlowText {
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10
        wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.canConfirmHistory===true
        text:visible?"Save generation "+notesRecovery.notesStore.historyPlanEvidence.plan.sequence+" // "
            +notesRecovery.notesStore.historyPlanEvidence.plan.snapshotBytes+" bytes to "
            +notesRecovery.notesStore.historyPlanEvidence.plan.path+". Preserve all earlier generations. No restore or deletion.":""
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"confirmNotesHistory"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.canConfirmHistory===true
        accentColor:Colors.orange;labelPixelSize:10;label:"CONFIRM BACKUP CAPTURE"
        available:visible
        onLeftClicked:if(available)notesRecovery.notesStore.confirmHistoryCapture()
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"previewNotesRecoveryGeneration"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.historyEvidence?.status==="VERIFIED"
        accentColor:Colors.cyan;labelPixelSize:10;label:notesRecovery.notesStore?.recoveryPreviewBusy?"VERIFYING PREVIEW...":"PREVIEW SELECTED RECOVERY"
        available:visible&&notesRecovery.notesStore?.canPreviewRecovery===true
        onLeftClicked:if(available)notesRecovery.notesStore.requestRecoveryPreview()
    }
    TaskGlowText {
        objectName:"notesRecoveryPreviewHold"
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10
        wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.recoveryPreviewUnconfirmed===true
        text:"RECOVERY PREVIEW // HOLD; RECHECK CURRENT SOURCE AND SELECTED HISTORY"
    }
    Column {
        id:previewResult
        objectName:"notesRecoveryPreviewResult"
        width:parent.width;spacing:3
        readonly property var p:notesRecovery.notesStore?.recoveryPreviewEvidence
        readonly property var c:p?.comparison
        visible:p?.status==="VERIFIED_PREVIEW"
        height:visible?implicitHeight:0
        function row(label,r) {
            return !r?"":label+" // CURRENT "+r.current+" / BACKUP "+r.backup+
                " // CURRENT ONLY "+r.currentOnly+" / BACKUP ONLY "+r.backupOnly+
                " / CHANGED "+r.changed+" / SAME "+r.same
        }
        Repeater {
            model:previewResult.p?.status==="VERIFIED_PREVIEW"&&!!previewResult.c?[
                "GENERATION "+previewResult.p.sequence+" // "+(previewResult.c.snapshotExact?"EXACT CURRENT SNAPSHOT MATCH":"HISTORICAL DIFFERENCE"),
                "JSON SOURCE "+(previewResult.c.sourceExact?"EXACT":"DIFFERENT")+" // ASSET INVENTORY "+(previewResult.c.assetInventoryExact?"EXACT":"DIFFERENT")+
                    " // OWNER POLICY "+(previewResult.c.ownerPolicyExact?"EXACT":"DIFFERENT"),
                previewResult.row("NOTES",previewResult.c.notes),previewResult.row("FOLDERS",previewResult.c.folders),previewResult.row("ASSETS",previewResult.c.assets),
                "ASSET BYTES // CURRENT "+previewResult.c.currentAssetBytes+" / BACKUP "+previewResult.c.backupAssetBytes+
                    " // REFERENCED ASSETS "+previewResult.c.currentReferences+" / "+previewResult.c.backupReferences,
                "SOURCE SCHEMA // CURRENT "+previewResult.c.currentSchema+" / BACKUP "+previewResult.c.backupSchema+
                    " // ID ALLOCATION "+(previewResult.c.allocationChanged?"CHANGED":"SAME")+
                    " // NOTE/FOLDER ORDER "+(previewResult.c.noteOrderChanged?"CHANGED":"SAME")+"/"+(previewResult.c.folderOrderChanged?"CHANGED":"SAME"),
                "READ-ONLY RECOVERY SCOPE // JSON SOURCE + ASSETS ONLY. NO RESTORE, REPLACEMENT OR DELETE."
            ]:[]
            TaskGlowText {
                required property string modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
                text:modelData;wrapMode:Text.WordWrap
            }
        }
    }
    Column {
        id:historyAudit
        objectName:"notesHistoryAudit"
        width:parent.width;spacing:3
        visible:notesRecovery.notesStore?.enrollmentStatusEvidence?.status==="ENROLLED"
        height:visible?implicitHeight:0
        readonly property var store:notesRecovery.notesStore
        TaskGlowText {
            objectName:"notesHistoryAuditStatus"
            width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
            text:historyAudit.store?.historyAuditHold?"PC HISTORY AUDIT // HOLD; CHAIN OR CUSTODY NOT CONFIRMED. RESTART EXPLICITLY."
                :historyAudit.store?.historyAuditAnchor===null||!historyAudit.store?.historyAuditAnchor
                    ?"PC HISTORY AUDIT // NOT CHECKED"
                    :"PC HISTORY AUDIT // "+(historyAudit.store.historyAuditVerified+historyAudit.store.historyAuditFailed)
                        +" OF "+historyAudit.store.historyAuditAnchor.count+" CHECKED"
                        +" // VERIFIED "+historyAudit.store.historyAuditVerified+" / FAILED "+historyAudit.store.historyAuditFailed
                        +" / NOT YET CHECKED "+(historyAudit.store.historyAuditAnchor.count-historyAudit.store.historyAuditVerified-historyAudit.store.historyAuditFailed)
        }
        TaskGlowText {
            width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
            visible:!historyAudit.store?.historyAuditHold&&historyAudit.store?.historyAuditFirstFailed!==null
                &&historyAudit.store?.historyAuditFirstFailed!==undefined
            text:visible?"FIRST FAILED VERIFICATION // GENERATION "+historyAudit.store.historyAuditFirstFailed:""
        }
        Repeater {
            model:historyAudit.store?.historyAuditHold?[]:(historyAudit.store?.historyAuditBatch??[])
            TaskGlowText {
                required property var modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
                text:"GENERATION "+modelData.sequence+" // "+(modelData.status==="VERIFIED"?"EXACT ARTIFACT VERIFIED":"FAILED VERIFICATION")+" // "+modelData.snapshotBytes+" BYTES"
            }
        }
        ActionButton {
            onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
            objectName:"startNotesHistoryAudit"
            width:Math.min(parent.width,210);height:32;accentColor:Colors.cyan;labelPixelSize:10
            label:historyAudit.store?.historyAuditAnchor?"RESTART HISTORY AUDIT":"START HISTORY AUDIT"
            available:historyAudit.store?.canStartHistoryAudit===true
            onLeftClicked:if(available)historyAudit.store.requestHistoryAudit(true)
        }
        ActionButton {
            onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
            objectName:"nextNotesHistoryAudit"
            width:Math.min(parent.width,210);height:visible?32:0;accentColor:Colors.cyan;labelPixelSize:10
            visible:historyAudit.store?.historyAuditNext!==null&&historyAudit.store?.historyAuditNext!==undefined&&!historyAudit.store?.historyAuditHold
            label:"CHECK NEXT AUDIT BATCH"
            available:visible&&historyAudit.store?.canContinueHistoryAudit===true
            onLeftClicked:if(available)historyAudit.store.requestHistoryAudit(false)
        }
        TaskGlowText {
            width:parent.width;height:implicitHeight;color:Colors.white;font.pixelSize:9;wrapMode:Text.WordWrap
            text:"READ ONLY // TWO ARCHIVED GENERATIONS PER EXPLICIT CHECK. EACH RESULT IS POINT-IN-TIME; NO REPAIR OR RESTORE."
        }
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"prepareNotesRecoveryPlan"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.recoveryPlanEligible===true
        accentColor:Colors.cyan;labelPixelSize:10
        label:notesRecovery.notesStore?.recoveryPlanBusy?"VERIFYING PLAN...":"PREVIEW RECOVERY PLAN"
        available:visible&&notesRecovery.notesStore?.canBuildRecoveryPlan===true
        onLeftClicked:if(available)notesRecovery.notesStore.requestRecoveryPlan()
    }
    TaskGlowText {
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.recoveryPreviewEvidence?.status==="VERIFIED_PREVIEW"
            &&notesRecovery.notesStore?.recoveryPlanEligible!==true
        text:"RECOVERY PLAN // AUDIT THIS EXACT GENERATION FIRST."
    }
    TaskGlowText {
        objectName:"notesRecoveryPlanHold"
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.recoveryPlanUnconfirmed===true
        text:"RECOVERY PLAN // HOLD; RECHECK AUDIT, CUSTODY AND SELECTED GENERATION."
    }
    Column {
        id:recoveryPlan
        objectName:"notesRecoveryPlanResult"
        width:parent.width;spacing:3
        readonly property var evidence:notesRecovery.notesStore?.recoveryPlanEvidence
        readonly property var p:evidence?.plan
        visible:evidence?.status==="VERIFIED_PLAN"&&!!p
        height:visible?implicitHeight:0
        Repeater {
            model:recoveryPlan.evidence?.status==="VERIFIED_PLAN"&&!!recoveryPlan.p?[
                "VERIFIED RECOVERY PLAN // GENERATION "+recoveryPlan.p.sequence+" OF "+recoveryPlan.p.auditAnchor.count,
                "PLAN RECEIPT SHA-256 // "+recoveryPlan.evidence.planSha256,
                "PRESERVE CURRENT NOTES AND ALL BACKUP GENERATIONS // NO REPLACEMENT",
                "DETACHED CANDIDATE ONLY // "+recoveryPlan.p.comparison.notes.backup+" NOTES / "+recoveryPlan.p.comparison.folders.backup+
                    " FOLDERS / "+recoveryPlan.p.comparison.assets.backup+" ASSETS / "+recoveryPlan.p.retained.snapshotBytes+" SNAPSHOT BYTES",
                "CURRENT-ONLY RECORDS REMAIN IN CURRENT NOTEBOOK // "+recoveryPlan.p.comparison.notes.currentOnly+
                    " NOTES / "+recoveryPlan.p.comparison.folders.currentOnly+" FOLDERS / "+recoveryPlan.p.comparison.assets.currentOnly+" ASSETS",
                "NEXT: SELECT AND APPROVE AN INDEPENDENT TARGET, REVERIFY EXACT BYTES BEFORE ANY FUTURE RECOVERY.",
                "READ-ONLY RECIPE // NO TARGET SELECTED, NO COPY, RESTORE, WRITE OR DELETE."
            ]:[]
            TaskGlowText {
                required property string modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
                text:modelData;wrapMode:Text.WordWrap
            }
        }
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"chooseNotesRecoveryTarget"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.recoveryPlanEvidence?.status==="VERIFIED_PLAN"
        accentColor:Colors.cyan;labelPixelSize:10
        label:notesRecovery.notesStore?.recoveryTargetBusy?"REVIEWING TARGET...":"REVIEW DETACHED TARGET"
        available:visible&&notesRecovery.notesStore?.canReviewRecoveryTarget===true
        onLeftClicked:if(available)notesRecovery.notesStore.chooseRecoveryTarget()
    }
    TaskGlowText {
        objectName:"notesRecoveryTargetHold"
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.recoveryTargetUnconfirmed===true
        text:"DETACHED TARGET // HOLD; CHOOSE AN INDEPENDENT PRIVATE LOCAL FOLDER AND RECHECK PLAN."
    }
    Column {
        id:recoveryTarget
        objectName:"notesRecoveryTargetResult"
        width:parent.width;spacing:3
        readonly property var evidence:notesRecovery.notesStore?.recoveryTargetEvidence
        readonly property var t:evidence?.target
        visible:["VERIFIED_TARGET","EXISTING_TARGET"].includes(evidence?.status)&&!!t
        height:visible?implicitHeight:0
        Repeater {
            model:["VERIFIED_TARGET","EXISTING_TARGET"].includes(recoveryTarget.evidence?.status)&&!!recoveryTarget.t?[
                "VERIFIED DETACHED TARGET // REVIEW ONLY",
                recoveryTarget.t.path+" / "+recoveryTarget.t.candidateName,
                (recoveryTarget.evidence.status==="VERIFIED_TARGET"?"NEW CHILD NAME AVAILABLE":"EXISTING CHILD // NO OVERWRITE")+" // SPACE BUDGET "+recoveryTarget.t.requiredBytes+" BYTES",
                "TARGET RECEIPT SHA-256 // "+recoveryTarget.evidence.targetSha256,
                "EXPECTED CANDIDATE RECEIPT SHA-256 // "+recoveryTarget.evidence.expectedCandidateReceiptSha256,
                "NO CHILD CREATED, NO RECOVERY COPY, NO ACTIVE REPLACEMENT OR WRITE GRANT."
            ]:[]
            TaskGlowText {
                required property string modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
                text:modelData;wrapMode:Text.WordWrap
            }
        }
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"acknowledgeNotesRecoveryCopyReview"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:notesRecovery.notesStore?.recoveryTargetEvidence?.status==="VERIFIED_TARGET"
        accentColor:Colors.orange;labelPixelSize:10
        label:"CONFIRM COPY REVIEW ONLY"
        available:visible&&notesRecovery.notesStore?.canAcknowledgeCopyReview===true
        onLeftClicked:if(available)notesRecovery.notesStore.acknowledgeCopyReview()
    }
    TaskGlowText {
        objectName:"notesRecoveryCopyReviewStatus"
        width:parent.width;height:visible?implicitHeight:0;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
        visible:notesRecovery.notesStore?.recoveryCopyReviewHold===true||!!notesRecovery.notesStore?.recoveryCopyReviewEvidence
        text:notesRecovery.notesStore?.recoveryCopyReviewHold?"COPY REVIEW // HOLD; RECHECK PLAN AND TARGET."
            :"COPY REVIEW ACKNOWLEDGED // "+(notesRecovery.notesStore?.recoveryCopyReviewEvidence?.reviewSha256??"")
                +" // NOT PERMISSION TO COPY. SEPARATE APPROVAL REQUIRED."
    }
    ActionButton {
        onWheel:event=>{if(notesRecovery.scrollWheel)notesRecovery.scrollWheel(event)}
        objectName:"checkNotesDetachedCandidate"
        width:Math.min(parent.width,210);height:visible?32:0
        visible:["VERIFIED_TARGET","EXISTING_TARGET"].includes(notesRecovery.notesStore?.recoveryTargetEvidence?.status)
        accentColor:Colors.cyan;labelPixelSize:10;label:"CHECK DETACHED CANDIDATE"
        available:visible&&notesRecovery.notesStore?.canCheckDetachedCandidate===true
        onLeftClicked:if(available)notesRecovery.notesStore.checkDetachedCandidate()
    }
    Column {
        id:candidateReview
        objectName:"notesDetachedCandidateReviewResult"
        width:parent.width;spacing:3
        readonly property var e:notesRecovery.notesStore?.recoveryCandidateReviewEvidence
        readonly property var s:e?.summary
        visible:notesRecovery.notesStore?.recoveryCandidateReviewHold===true||!!e
        height:visible?implicitHeight:0
        TaskGlowText {
            objectName:"notesDetachedCandidateStatus"
            width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10;wrapMode:Text.WordWrap
            text:notesRecovery.notesStore?.recoveryCandidateReviewHold?"DETACHED CANDIDATE // HOLD; EXACT RECEIPT OR BYTES NOT CONFIRMED."
                :candidateReview.e?.status==="NOT_PRESENT"?"DETACHED CANDIDATE // NOT PRESENT; NOTHING CREATED."
                :"VERIFIED IMPORT REVIEW // EXACT DETACHED SOURCE AND ASSETS. NO IMPORT OR RESTORE."
        }
        Repeater {
            model:candidateReview.e?.status==="VERIFIED_IMPORT_REVIEW"&&!!candidateReview.s?[
                "CANDIDATE RECEIPT SHA-256 // "+candidateReview.e.candidateReceiptSha256,
                "DETACHED CONTENT // "+candidateReview.s.notes+" NOTES / "+candidateReview.s.folders+" FOLDERS / "+candidateReview.s.assets+" ASSETS",
                "ASSET BYTES "+candidateReview.s.assetBytes+" / REFERENCES "+candidateReview.s.references+" // SNAPSHOT "+candidateReview.s.snapshotBytes+" BYTES",
                "READ-ONLY IMPORT REVIEW // NO ACTIVE NOTEBOOK CHANGE, NO WRITE GRANT."
            ]:[]
            TaskGlowText {
                required property string modelData
                width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10;text:modelData;wrapMode:Text.WordWrap
            }
        }
    }
    TaskGlowText {
        width:parent.width;height:implicitHeight;color:Colors.orange;font.pixelSize:10
        text:notesRecovery.destinationReport.nasLabel;wrapMode:Text.WordWrap
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.orange
        font.pixelSize: 10
        text: notesRecovery.report.backupLabel
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.orange
        font.pixelSize: 10
        text: notesRecovery.report.offsiteLabel
        wrapMode: Text.WordWrap
    }
    TaskGlowText {
        width: parent.width
        height: implicitHeight
        color: Colors.white
        font.pixelSize: 9
        text: notesRecovery.report.keyringLabel
        wrapMode: Text.WordWrap
    }
}
