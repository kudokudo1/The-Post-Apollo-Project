import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import "NotesRecoveryStatusPolicy.js" as RecoveryStatusPolicy

// One flight; no polling, no retry. Join child exit and stdout completion.
Scope {
    id: gate
    property string dataDirectory: ""
    property bool busy: false
    property bool attachmentCandidateEnabled: false
    property bool activationCandidateEnabled: false
    property var requestExpected: null
    property var requestRef: null
    property int serial: 0
    property string token: ""
    property string operation: ""
    property string frame: ""
    property string response: ""
    property bool exited: false
    property bool streamed: false
    property bool timedOut: false
    property int exitCode: -1
    signal completed(string operation,var data,string error)

    function requestDestinationPicker() { return requestLocalDirectoryPicker(false); }
    function requestRecoveryTargetPicker() { return requestLocalDirectoryPicker(true); }
    function requestLocalDirectoryPicker(recoveryTarget) {
        if(busy||worker.running||serial>=2147483647||dataDirectory==="") return false;
        requestExpected=null;requestRef=null;
        token=String(++serial);operation=recoveryTarget===true?"recovery_target_pick":"capture_destination_pick";frame="";
        busy=true;exited=false;streamed=false;timedOut=false;response="";exitCode=-1;
        const exactToken=token,exactOp=operation,exactDirectory=dataDirectory;
        const accepted=CredenzaFilePicker.request(gate,{mode:"directory",extensions:[],title:recoveryTarget===true?"REVIEW INDEPENDENT PRIVATE NOTES RECOVERY DESTINATION":"CHOOSE EXISTING PRIVATE NOTES BACKUP FOLDER"},urls=>{
            if(!busy||token!==exactToken||operation!==exactOp||dataDirectory!==exactDirectory){exitCode=1;exited=true;streamed=true;settle();return;}
            frame=JSON.stringify({uri:urls[0]})+"\n";deadline.interval=15000;deadline.restart();
            worker.exec({command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),"--notes-inspect-uri-stdin"]});
        },()=>{if(busy&&token===exactToken&&operation===exactOp){exitCode=1;exited=true;streamed=true;settle();}});
        if(!accepted){busy=false;operation="";return false;}
        return true;
    }
    Component.onDestruction:if(CredenzaFilePicker.owns(gate))CredenzaFilePicker.cancel(gate,false)
    function request(op,expected,source) {
        if (busy || worker.running || serial>=2147483647 || dataDirectory==="") return false;
        const activationOp=["attachment_preflight","attachment_backup","attachment_activate"].includes(op);
        if (activationOp) {
            if (!activationCandidateEnabled) return false;
        } else if (op!=="load" && op!=="save" && op!=="ai_scope_check" && op!=="recovery_status" && op!=="capture_scope_review" && op!=="capture_destination_review" && !["pc_enrollment_prepare","pc_enrollment_confirm","pc_enrollment_status","pc_history_prepare","pc_history_confirm","pc_history_status","pc_recovery_preview","pc_history_audit","pc_recovery_plan","pc_recovery_target_review","pc_recovery_copy_review","pc_recovery_candidate_status"].includes(op) && (!attachmentCandidateEnabled || !["attachment_import","attachment_resolve","attachment_save","attachment_select","attachment_inspect","attachment_recover"].includes(op))) return false;
        if (["recovery_status","capture_scope_review"].includes(op) && (source!==null || typeof expected!=="string"
                || !/^(ABSENT|[0-9a-f]{64})$/.test(expected))) return false;
        if(op==="capture_destination_review" && (!RecoveryStatusPolicy.validDestinationPath(source)
                || typeof expected!=="string"||!/^(ABSENT|[0-9a-f]{64})$/.test(expected))) return false;
        if (["pc_enrollment_prepare","pc_enrollment_confirm","pc_enrollment_status","pc_history_prepare","pc_history_confirm","pc_history_status","pc_recovery_preview","pc_history_audit","pc_recovery_plan","pc_recovery_target_review","pc_recovery_copy_review","pc_recovery_candidate_status"].includes(op)
                && (typeof expected!=="string"||!/^(ABSENT|[0-9a-f]{64})$/.test(expected))) return false;
        if(op==="pc_enrollment_status"&&source!==null) return false;
        requestExpected=expected;
        requestRef=(op==="ai_scope_check"||op==="pc_enrollment_prepare"||op==="pc_enrollment_confirm"||op.startsWith("pc_history_")||op==="pc_recovery_preview"||op==="pc_recovery_plan"||op==="pc_recovery_target_review"||op==="pc_recovery_copy_review"||op==="pc_recovery_candidate_status") ? JSON.parse(JSON.stringify(source)) :
            (op==="attachment_resolve" || op==="attachment_recover" || op==="attachment_activate" || op==="capture_destination_review")?source:null;
        token=String(++serial);
        operation=op;
        frame=JSON.stringify({id:token,op:op,expected:expected,source:source})+"\n";
        if (frame.length>8*1024*1024) {frame="";return false;}
        busy=true;exited=false;streamed=false;timedOut=false;response="";exitCode=-1;
        deadline.interval=15000;deadline.restart();
        worker.exec({command:["/usr/bin/python3","-I","-B",
            Quickshell.shellPath("scripts/notes/json_writer_authority.py"),dataDirectory]});
        return true;
    }
    function validResult(op,data) {
        if (!data || typeof data!=="object") return false;
        const hash=/^(ABSENT|[0-9a-f]{64})$/;
        const ref=/^asset:[0-9a-f]{64}\.(png|svg)$/;
        const bounded=(v,max)=>Number.isInteger(v) && v>=0 && v<=max;
        const digest=v=>typeof v==="string" && /^[0-9a-f]{64}$/.test(v);
        if (op==="recovery_status")
            return typeof requestExpected==="string" && hash.test(requestExpected)
                && RecoveryStatusPolicy.valid(data);
        if (op==="capture_scope_review")
            return typeof requestExpected==="string" && hash.test(requestExpected)
                && RecoveryStatusPolicy.validCaptureReview(data);
        if(op==="capture_destination_review")
            return typeof requestExpected==="string"&&hash.test(requestExpected)
                && RecoveryStatusPolicy.validDestinationReview(data,requestRef);
        if(op==="pc_enrollment_prepare")
            return RecoveryStatusPolicy.validEnrollmentPlan(data,requestExpected,requestRef);
        if(op==="pc_enrollment_confirm"||op==="pc_enrollment_status")
            return RecoveryStatusPolicy.validEnrollmentStatus(data)
                && (op!=="pc_enrollment_confirm"||data.status==="HOLD"||
                    (data.status==="ENROLLED"&&data.path===requestRef?.plan?.directory?.path
                        &&data.receiptSha256===requestRef?.expectedReceiptSha256));
        if(op==="pc_history_prepare")
            return RecoveryStatusPolicy.validHistoryPlan(data,requestExpected,requestRef);
        if(op==="pc_history_confirm")
            return RecoveryStatusPolicy.validHistoryStatus(data)&&(data.status==="HOLD"||
                (data.status==="VERIFIED"&&data.generation===requestRef?.plan?.generation
                 &&data.receiptSha256===requestRef?.expectedReceiptSha256));
        if(op==="pc_history_status")
            return RecoveryStatusPolicy.validHistoryStatus(data)&&(data.status!=="VERIFIED"||requestRef===null||data.sequence===requestRef);
        if(op==="pc_recovery_preview")
            return RecoveryStatusPolicy.validRecoveryPreview(data,requestExpected,requestRef);
        if(op==="pc_history_audit")
            return RecoveryStatusPolicy.validHistoryAudit(data,requestRef);
        if(op==="pc_recovery_plan")
            return RecoveryStatusPolicy.validRecoveryPlan(data,requestExpected,requestRef);
        if(op==="pc_recovery_target_review")
            return RecoveryStatusPolicy.validRecoveryTarget(data,requestRef);
        if(op==="pc_recovery_copy_review")
            return RecoveryStatusPolicy.validCopyReview(data,requestRef);
        if(op==="pc_recovery_candidate_status")
            return RecoveryStatusPolicy.validCandidateReview(data,requestRef);
        if (op==="ai_scope_check")
            return !!requestRef && Object.keys(data).sort().join(",")==="fields,note,revision,sourceHash"
                && digest(data.sourceHash) && data.sourceHash===requestExpected
                && data.note===requestRef.note && data.revision===requestRef.revision
                && Array.isArray(data.fields) && Array.isArray(requestRef.fields)
                && data.fields.length===requestRef.fields.length
                && data.fields.every((f,i)=>f===requestRef.fields[i]);
        if (op==="attachment_preflight")
            return data.sourceHash===requestExpected && hash.test(data.sourceHash) &&
                ["legacy","strict"].includes(data.attachmentPolicy) &&
                bounded(data.notes,100) && bounded(data.references,64) &&
                bounded(data.assets,64) && bounded(data.assetBytes,16777216);
        if (op==="attachment_backup")
            return data.sourceHash===requestExpected && hash.test(data.sourceHash) &&
                digest(data.backupHash) && bounded(data.backupBytes,33554432) && data.backupBytes>0;
        if (op==="attachment_activate")
            return data.sourceHash===requestExpected && hash.test(data.sourceHash) &&
                data.attachmentPolicy==="strict" && digest(data.backupHash) && data.backupHash===requestRef;
        if (op==="attachment_inspect")
            return data.sourceHash===requestExpected && hash.test(data.sourceHash) && typeof data.reviewHash==="string" && /^[0-9a-f]{64}$/.test(data.reviewHash) && Number.isInteger(data.stages) && data.stages>=0 && data.stages<=128;
        if (op==="attachment_recover")
            return data.sourceHash===requestExpected && hash.test(data.sourceHash) && data.reviewHash===requestRef && typeof data.reviewHash==="string" && /^[0-9a-f]{64}$/.test(data.reviewHash) && Number.isInteger(data.removedStages) && data.removedStages>=0 && data.removedStages<=128;
        if (op==="attachment_import" || op==="attachment_select")
            return typeof data.ref==="string" && ref.test(data.ref) &&
                data.sourceHash===requestExpected && Number.isInteger(data.bytes) &&
                data.bytes>0 && data.bytes<=2097152;
        if (op==="attachment_resolve")
            return typeof data.ref==="string" && data.ref===requestRef && ref.test(data.ref) &&
                Number.isInteger(data.bytes) && data.bytes>0 && data.bytes<=2097152 &&
                typeof data.base64==="string" && data.base64.length===4*Math.ceil(data.bytes/3) &&
                /^[A-Za-z0-9+/]+={0,2}$/.test(data.base64) &&
                (data.base64.endsWith("==")?2:data.base64.endsWith("=")?1:0)===(3-data.bytes%3)%3;
        if (typeof data.sourceHash!=="string" || !hash.test(data.sourceHash)) return false;
        if (op==="save" || op==="attachment_save") return data.sourceHash!=="ABSENT";
        return op==="load" && ["legacy","strict"].includes(data.attachmentPolicy) && ((data.source===null && data.sourceHash==="ABSENT") ||
            (typeof data.source==="string" && data.sourceHash!=="ABSENT"));
    }
    function settle() {
        if (!busy || !exited || !streamed) return;
        deadline.stop();
        const op=operation;
        let data=null, error="RESULT_NOT_CONFIRMED";
        if(op==="capture_destination_pick"||op==="recovery_target_pick") {
            if(!timedOut&&exitCode===1&&response.trim()==="") error="PICK_CANCELLED";
            else if(!timedOut&&exitCode===0&&response.length<=16000) {
                try {
                    const selected=JSON.parse(response);
                    if(RecoveryStatusPolicy.validPickerResult(selected)) {data=selected;error="";}
                } catch(_) {}
            }
        } else if (!timedOut && exitCode===0 && response.length<=8*1024*1024) {
            try {
                const r=JSON.parse(response);
                if (r && r.id===token && r.op===op && typeof r.ok==="boolean") {
                    if (r.ok===true && r.error==="" && validResult(op,r.data)) {
                        data=r.data;error="";
                    } else if (r.ok===false && r.data===null && /^[A-Z0-9_]{1,80}$/.test(r.error)) error=r.error;
                }
            } catch(e) {}
        }
        frame="";response="";busy=false;operation="";requestExpected=null;requestRef=null;
        completed(op,data,error);
    }
    Timer {
        id: deadline
        interval: 15000
        repeat: false
        onTriggered: {
            gate.timedOut=true;gate.frame="";
            if (worker.running) worker.running=false;
            // Do not start another child until both callbacks have drained.
        }
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            if (gate.timedOut) {worker.running=false;return;}
            if(gate.frame!=="") worker.write(gate.frame);gate.frame="";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!gate.busy) return;
                gate.response=String(text||"");gate.streamed=true;gate.settle();
            }
        }
        stderr: StdioCollector {}
        onExited: function(code,status) {
            if (!gate.busy) return;
            gate.exitCode=Number(code);gate.exited=true;gate.settle();
        }
    }
}
