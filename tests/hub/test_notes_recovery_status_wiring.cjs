#!/usr/bin/env node
"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=f=>fs.readFileSync(path.join(root,f),"utf8");
const policy={};
vm.runInNewContext(read("services/hub/NotesRecoveryStatusPolicy.js")
    .replace(/^\.pragma library\s*/m,""),policy);
const record={
    version:1,owner:"notes",statusOnly:true,localEvidenceOnly:true,
    sourceStatus:"JSON_REVIEWED_SOURCE",backupStatus:"NOT_INSPECTED",
    candidateStatus:"NOT_INSPECTED",lineageStatus:"NOT_INSPECTED",
    branchStatus:"NOT_INSPECTED",compositionStatus:"NOT_INSPECTED",
    offsiteStatus:"NOT_ENROLLED",keyringStatus:"NOT_INSPECTED_BY_NOTES",
    realGrantActive:false,keyringUnlocked:false,offsiteBackupVerified:false,
    liveWriteReady:false,canCapture:false,canDecrypt:false,canPreview:false,
    canClear:false,canRestore:false,canWriteNotes:false
};
assert.equal(policy.valid(record),true);
assert.equal(policy.view(record,true,false,false).sourceLabel,"NOTES SOURCE // LAST CHECK VERIFIED");
for(const patch of [
    {sourceStatus:"fixture malicious secret"},{sourceStatus:["JSON_REVIEWED_SOURCE"]},
    {sourceHash:"private"},{source:"private"},{backupStatus:"LOCAL_BACKUP_MATCHES_REVIEWED_SOURCE"},
    {lineageStatus:"LOCAL_LINEAGE_VERIFIED"},{offsiteStatus:"ENROLLED"},
    {keyringUnlocked:true},{realGrantActive:true},{canRestore:true},{canWriteNotes:true}
]) {
    const bad={...record,...patch};
    assert.equal(policy.valid(bad),false);
    const view=policy.view(bad,true,false,false);
    assert.equal(view.sourceLabel,"NOTES SOURCE // RESULT NOT CONFIRMED");
    assert.equal(view.canRestore,false);
    assert.equal(view.canWriteNotes,false);
    assert.equal(JSON.stringify(view).includes("fixture malicious secret"),false);
}
assert.equal(policy.view(null,false,false,false).canCheck,false);
assert.equal(policy.view(null,true,true,false).canCheck,false);
assert.equal(policy.view(null,true,false,true).sourceLabel,"NOTES SOURCE // RESULT NOT CONFIRMED");
const capture={...record,captureScopeStatus:"JSON_ASSET_SCOPE_REVIEWED",snapshotBytes:1024};
assert.equal(policy.validCaptureReview(capture),true);
assert.equal(policy.valid(capture),false);
assert.equal(policy.captureView(capture,true,false,false).label,"CAPTURE SCOPE // REVIEWED (NOT SAVED)");
assert.equal(policy.captureView(capture,true,false,false).canCapture,false);
for(const patch of [
    {snapshotBytes:0},{snapshotBytes:33554433},{snapshotBytes:1.5},
    {snapshotBytes:42,captureScopeStatus:"JSON_ASSET_SCOPE_REVIEW_REQUIRED"},
    {sourceStatus:"SOURCE_CHANGED"},{captureScopeStatus:"CAPTURED"},
    {canCapture:true},{canRestore:true},{snapshotHash:"private"},
    {path:"private"},{receipt:{id:"private"}}
])assert.equal(policy.validCaptureReview({...capture,...patch}),false);
assert.equal(policy.validCaptureReview({...capture,sourceStatus:"SOURCE_CHANGED",captureScopeStatus:"NOT_INSPECTED",snapshotBytes:0}),true);
const destination={version:1,owner:"notes",statusOnly:true,destinationStatus:"PC_LOCAL_DIRECTORY_REVIEWED",
    path:"/fictional/private",directoryIdentity:{device:"1",inode:"2",mountId:"3",filesystem:"ext4"},scope:capture};
assert.equal(policy.validPickerResult({version:1,folder:destination.path}),true);
for(const bad of ["/","//remote/path","/a/../b","relative","/a/","/a\\b"])
    assert.equal(policy.validPickerResult({version:1,folder:bad}),false);
assert.equal(policy.validDestinationReview(destination,destination.path),true);
assert.equal(policy.validDestinationReview(destination,"/other"),false);
assert.equal(policy.validDestinationReview({...destination,directoryIdentity:{...destination.directoryIdentity,filesystem:"nfs"}},destination.path),false);
assert.equal(policy.validDestinationReview({...destination,canCapture:true},destination.path),false);
assert.equal(policy.destinationView(destination,true,false,false).canCapture,false);
assert.equal(policy.destinationView(destination,true,false,false).canReviewEnrollment,true);
assert.equal(policy.destinationView(destination,true,false,true).canEnroll,false);
const plan=policy.enrollmentPlanView(destination);
assert.equal(plan.available,true);
assert.equal(plan.retention,"PROPOSED RETENTION // APPEND ONLY; NO AUTOMATIC DELETE");
for(const key of ["canEnroll","canCapture","canDelete","canRestore"])assert.equal(plan[key],false);
assert.equal(policy.enrollmentPlanView({...destination,path:"bad"}).available,false);

assert.equal(policy.destinationView({...destination,path:"fictional secret"},true,false,false).label,"PC LOCAL // RESULT NOT CONFIRMED");
assert.equal(policy.validDestinationReview({...destination,destinationStatus:"DESTINATION_PRIVATE_REQUIRED",path:null,directoryIdentity:null},null),true);
const pane=read("widgets/tasks/TaskRecoveryStatusPaneM13q.qml");
const section=read("widgets/tasks/NotesRecoveryStatusSection.qml");
const store=read("services/hub/ApolloHubNotesStore.qml");
const bridge=read("services/hub/NotesJsonWriterBridge.qml");
const writer=read("scripts/notes/json_writer_authority.py");
assert.equal((pane.match(/NotesRecoveryStatusSection\s*\{/g)||[]).length,1);
assert.match(pane,/notesStore: ApolloHubNotesStore/);
assert.equal((pane.match(/ConnectionsBroker\.checkAvailability\(\)/g)||[]).length,1);
assert.match(section,/notesRecovery\.notesStore\.requestRecoveryStatusCheck\(\)/);
assert.match(store,/authority\.request\("recovery_status",recoveryStatusPendingHash,null\)/);
assert.match(store,/reviewed!==notes\.sourceHash/);
assert.match(store,/onSourceHashChanged: clearRecoveryStatusObservation\(\)/);
assert.match(bridge,/RecoveryStatusPolicy\.valid\(data\)/);
assert.equal((bridge.match(/Process\s*\{/g)||[]).length,1);
assert.match(writer,/elif op=="recovery_status":/);
assert.match(writer,/elif op=="capture_scope_review":/);
assert.match(writer,/elif op=="capture_destination_review":/);
assert.match(bridge,/requestDestinationPicker\(\)/);
assert.match(bridge,/--notes-backup-destination/);
assert.match(section,/notesRecovery\.notesStore\.requestCaptureDestination\(\)/);
assert.match(section,/reviewNotesEnrollmentPlan/);
assert.equal(writer.includes("pc_destination_enrollment_candidate"),false,"candidate enrollment must not be a production CLI operation");
assert.match(bridge,/RecoveryStatusPolicy\.validCaptureReview\(data\)/);
assert.match(store,/authority\.request\("capture_scope_review",captureReviewPendingHash,null\)/);
assert.match(section,/notesRecovery\.notesStore\.requestCaptureScopeReview\(\)/);
assert.match(writer,/if strict\["source"\] is not None: return 2/);
assert.match(writer,/root,expected,_owner=sys\.modules\[__name__\]\)/);
for(const forbidden of ["Process {","FileView {","Timer {","Component.onCompleted",
    "sourceHash","storagePath","document","requestReviewedRecovery","ConnectionsBroker",
    "reloadFromDisk","requestConsumerRefresh","Qt.openUrlExternally"]) {
    assert.equal(section.includes(forbidden),false,forbidden);
}
console.log("Notes recovery status exact fail-closed schema and one-owner wiring PASS");
