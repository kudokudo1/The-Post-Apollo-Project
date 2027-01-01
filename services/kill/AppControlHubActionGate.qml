import QtQuick
import Quickshell
import Quickshell.Io
import "KillPriorityCustody.js" as Priority
import "KillAffinityCustody.js" as Affinity
import "KillIoPriorityCustody.js" as IoPriority
import "KillGroupReview.js" as GroupReview
import "AppSupportRecoveryPolicy.js" as Support

// AppControl-owned bridge. Hub never receives ProcessControl, TaskSafety,
// ProcessLimits or raw ProcessTelemetry. Only explicit typed requests and
// read-only status are exposed. Each final action probes Linux PID birth time.
Scope {
    id: gate

    required property var ownerRows
    required property var safetyOwner
    required property var presentationOwner
    required property var controlOwner
    required property var limitsOwner
    required property var refreshOwner

    property bool bulkBlocked: false
    property var appSupportObservation: null
    property var pending: null
    property bool busy: false
    property string feedback: ""
    property string probeReply: ""
    property bool probeExited: false
    property bool probeStdoutDone: false
    property int probeExitStatus: -1
    property int limitDispatchSerial: 0
    property int probeExitCode: -1

    // Shared action gate projects durable helper custody and owns subprocess lifecycle.
    // No UI admission is enabled until restoration lifetime is qualified.
    property var priorityRecords: ({})
    property var affinityRecords: ({})
    property var ioPriorityRecords: ({})
    property var groupReview: null
    property string groupReviewBytes: ""
    property string groupPendingBytes: ""
    property bool groupOutcomeUnknown: false
    onBusyChanged: if (busy) clearGroupReview()
    onPendingChanged: {
        if (pending) clearGroupReview();
        if (!pending) groupPendingBytes="";
    }
    onBulkBlockedChanged: if (bulkBlocked) clearGroupReview()
    property var priorityRequest: null
    property int prioritySerial: 0
    property bool priorityExited: false
    property bool priorityOutDone: false
    property bool priorityErrDone: false
    property bool priorityTimedOut: false
    property int priorityExitCode: -1
    property int priorityExitStatus: -1
    property string priorityOutput: ""
    property string priorityErrors: ""

    function priorityRecordFor(pid,birth,name) {
        return priorityRecords[Priority.key(pid,birth,name)] || null;
    }
    function priorityEligible(pid,birth,name) {
        const row=exactRow(pid,birth,name);
        // Initial lane never permits protected targets, even if unlocked.
        return !!row && !safetyOwner.requiresDangerUnlock(row)
            && !bulkBlocked && !limitsOwner.applyLoading && !limitsOwner.queuedRequest;
    }
    function capturePriority(pid,birth,name) {
        if (busy || pending || !priorityEligible(pid,birth,name)) return false;
        const record=priorityRecordFor(pid,birth,name);
        if (record && record.state==="unknown") return false;
        return startPriority({pid:pid,startTicks:birth,comm:name,operation:"capture"});
    }
    function preparePriority(pid,birth,name,operation,target) {
        if (busy || pending || !priorityEligible(pid,birth,name)) return false;
        const plan=Priority.request(priorityRecordFor(pid,birth,name),operation,target);
        if (!plan) {
            feedback="PRIORITY BASELINE OR REVERSIBILITY UNAVAILABLE // REFUSED";
            return false;
        }
        pending=Object.assign({pid:pid,startTicks:birth,name:name,action:"priority"},plan);
        feedback="REVIEW AND CONFIRM PRIORITY // NOT EXECUTED";
        return true;
    }
    function confirmPriority(req) {
        if (!priorityEligible(req.pid,req.startTicks,req.name)) {
            finishRequest("PRIORITY TARGET OR SAFETY STATE CHANGED // REFUSED");
            return false;
        }
        const plan=Priority.request(priorityRecordFor(req.pid,req.startTicks,req.name),req.operation,req.target);
        if (!plan || plan.original!==req.original || !Priority.equal(plan.expectedSnapshot,req.expectedSnapshot)) {
            finishRequest("PRIORITY BASELINE CHANGED // REFUSED");
            return false;
        }
        if (!startPriority(Object.assign({pid:req.pid,startTicks:req.startTicks,comm:req.name},plan))) {
            finishRequest("PRIORITY HELPER UNAVAILABLE // NO ACTION");
            return false;
        }
        return true;
    }
    function affinityRecordFor(pid,birth,name) {
        return affinityRecords[Priority.key(pid,birth,name)] || null;
    }
    function affinityEligible(pid,birth,name) {
        return priorityEligible(pid,birth,name);
    }
    function captureAffinity(pid,birth,name) {
        if (busy || pending || !affinityEligible(pid,birth,name)) return false;
        const record=affinityRecordFor(pid,birth,name);
        if (record && record.state==="unknown") return false;
        return startPriority({pid:pid,startTicks:birth,comm:name,operation:"capture",resource:"affinity"});
    }
    function prepareAffinity(pid,birth,name,operation,target) {
        if (busy || pending || !affinityEligible(pid,birth,name)) return false;
        const plan=Affinity.request(affinityRecordFor(pid,birth,name),operation,target);
        if (!plan) {
            feedback="AFFINITY BASELINE OR MASK UNAVAILABLE // REFUSED";
            return false;
        }
        pending=Object.assign({pid:pid,startTicks:birth,name:name,action:"affinity"},plan);
        feedback="REVIEW AND CONFIRM AFFINITY // NOT EXECUTED";
        return true;
    }
    function confirmAffinity(req) {
        if (busy || !req || req!==pending || req.action!=="affinity") return false;
        if (!affinityEligible(req.pid,req.startTicks,req.name)) {
            finishRequest("AFFINITY TARGET OR SAFETY STATE CHANGED // REFUSED");
            return false;
        }
        const plan=Affinity.request(affinityRecordFor(req.pid,req.startTicks,req.name),req.operation,req.target);
        if (!plan || !Affinity.same(plan.original,req.original)
                || !Affinity.equal(plan.expectedSnapshot,req.expectedSnapshot)) {
            finishRequest("AFFINITY BASELINE CHANGED // REFUSED");
            return false;
        }
        if (!startPriority(Object.assign({pid:req.pid,startTicks:req.startTicks,comm:req.name,resource:"affinity"},plan))) {
            finishRequest("AFFINITY HELPER UNAVAILABLE // NO ACTION");
            return false;
        }
        return true;
    }
    function ioPriorityRecordFor(pid,birth,name) {
        return ioPriorityRecords[Priority.key(pid,birth,name)] || null;
    }
    function ioPriorityEligible(pid,birth,name) {
        return priorityEligible(pid,birth,name);
    }
    function captureIoPriority(pid,birth,name) {
        if (busy || pending || !ioPriorityEligible(pid,birth,name)) return false;
        const record=ioPriorityRecordFor(pid,birth,name);
        if (record && record.state==="unknown") return false;
        return startPriority({pid:pid,startTicks:birth,comm:name,operation:"capture",resource:"ioPriority"});
    }
    function prepareIoPriority(pid,birth,name,operation,target) {
        if (busy || pending || !ioPriorityEligible(pid,birth,name)) return false;
        const plan=IoPriority.request(ioPriorityRecordFor(pid,birth,name),operation,target);
        if (!plan) {
            feedback="I/O PRIORITY BASELINE UNAVAILABLE // REFUSED";
            return false;
        }
        pending=Object.assign({pid:pid,startTicks:birth,name:name,action:"ioPriority"},plan);
        feedback="REVIEW AND CONFIRM I/O PRIORITY // NOT EXECUTED";
        return true;
    }
    function confirmIoPriority(req) {
        if (busy || !req || req!==pending || req.action!=="ioPriority") return false;
        if (!ioPriorityEligible(req.pid,req.startTicks,req.name)) {
            finishRequest("I/O PRIORITY TARGET OR SAFETY STATE CHANGED // REFUSED");
            return false;
        }
        const plan=IoPriority.request(ioPriorityRecordFor(req.pid,req.startTicks,req.name),req.operation,req.target);
        if (!plan || plan.original!==req.original || !IoPriority.equal(plan.expectedSnapshot,req.expectedSnapshot)) {
            finishRequest("I/O PRIORITY BASELINE CHANGED // REFUSED");
            return false;
        }
        if (!startPriority(Object.assign({pid:req.pid,startTicks:req.startTicks,comm:req.name,resource:"ioPriority"},plan))) {
            finishRequest("I/O PRIORITY HELPER UNAVAILABLE // NO ACTION");
            return false;
        }
        return true;
    }
    function clearGroupReview() {
        groupReview=null;
        groupReviewBytes="";
    }
    function groupMembersEligible(plan) {
        return !!plan && plan.scope && Array.isArray(plan.scope.members)
            && plan.scope.members.length>0
            && plan.scope.members.every(m=>priorityEligible(m.pid,m.startTicks,m.comm));
    }
    function requestGroupReview(pid,birth,name,kind,change,amount,direction,device) {
        if (busy || pending || groupOutcomeUnknown || !priorityEligible(pid,birth,name)
            || !GroupReview.control({kind:kind,device:device})
            || !["apply","restore"].includes(change)) return false;
        clearGroupReview();
        return startPriority({pid:pid,startTicks:birth,comm:name,resource:"groupLimit",
            operation:"review",kind:kind,change:change,amount:amount,direction:direction,device:device});
    }
    // Review output is not a pending action. The requesting UI must claim
    // the exact returned reference while its selection is still current.
    function claimGroupReview(plan) {
        if (busy || pending || groupOutcomeUnknown || !plan || plan!==groupReview
            || JSON.stringify(plan)!==groupReviewBytes || !groupMembersEligible(plan)) return false;
        const bytes=groupReviewBytes;
        const exact=JSON.parse(bytes);
        clearGroupReview();
        groupPendingBytes=bytes;
        pending={pid:exact.target.pid,startTicks:exact.target.startTicks,name:exact.target.comm,
            action:"groupLimit",plan:exact};
        feedback="REVIEW ALL AFFECTED GROUP MEMBERS // NOT EXECUTED";
        return true;
    }
    function confirmGroupLimit(req) {
        if (busy || !req || req!==pending || groupOutcomeUnknown || req.action!=="groupLimit"
            || !groupPendingBytes || JSON.stringify(req.plan)!==groupPendingBytes
            || !groupMembersEligible(req.plan)) {
            finishRequest("GROUP REVIEW OR SAFETY STATE CHANGED // REFUSED");
            return false;
        }
        if (!startPriority({pid:req.pid,startTicks:req.startTicks,comm:req.name,
                resource:"groupLimit",operation:"confirm",plan:JSON.parse(groupPendingBytes)})) {
            finishRequest("GROUP HELPER UNAVAILABLE // NO ACTION");
            return false;
        }
        return true;
    }
    function finishGroupTransport(req,raw) {
        const result=GroupReview.decode(req,raw);
        priorityRequest=null;
        if (req.operation==="review") {
            finishRequest(result && groupMembersEligible(result)
                ? "GROUP SCOPE OBSERVED // REVIEW REQUIRED" : "GROUP SCOPE UNAVAILABLE // REFUSED");
            if (result && groupMembersEligible(result)) {
                groupReviewBytes=JSON.stringify(result);
                groupReview=result;
            }
        } else {
            if (!result) groupOutcomeUnknown=true;
            finishRequest(result ? "GROUP KERNEL AND JOURNAL VERIFIED"
                : "GROUP OUTCOME UNKNOWN // NO RETRY");
            refreshOwner.restart();
        }
    }
    function startPriority(plan) {
        if (busy || priorityRequest) return false;
        const isAffinity=plan.resource==="affinity";
        const isIo=plan.resource==="ioPriority";
        const isGroup=plan.resource==="groupLimit";
        if (isGroup && (groupOutcomeUnknown || !priorityEligible(plan.pid,plan.startTicks,plan.comm)
            || (plan.operation==="review" ? !!pending
                : plan.operation!=="confirm" || !pending || pending.action!=="groupLimit"
                    || pending.pid!==plan.pid || pending.startTicks!==plan.startTicks || pending.name!==plan.comm
                    || !groupPendingBytes || JSON.stringify(plan.plan)!==groupPendingBytes
                    || !groupMembersEligible(plan.plan)))) return false;
        if (plan.resource!==undefined && !isAffinity && !isIo && !isGroup) return false;
        const label=isGroup ? "GROUP LIMIT" : isIo ? "I/O PRIORITY" : isAffinity ? "AFFINITY" : "PRIORITY";
        const url=String(Qt.resolvedUrl(isGroup ? "existing_group_control.py"
            : isIo ? "io_priority_control.py" : isAffinity ? "affinity_control.py" : "priority_control.py"));
        if (!url.startsWith("file:///")) return false;
        let path;
        try { path=decodeURIComponent(url.slice(7)); } catch(error) { return false; }
        priorityRequest=Object.assign({},plan,{serial:++prioritySerial});
        priorityExited=false; priorityOutDone=false; priorityErrDone=false;
        priorityTimedOut=false; priorityExitCode=-1; priorityExitStatus=-1;
        priorityOutput=""; priorityErrors="";
        busy=true;
        feedback=label+(plan.operation==="review" ? " // CHECKING AFFECTED MEMBERS"
            : plan.operation==="capture" ? " // CAPTURING ORIGINAL"
            : " // VERIFYING KERNEL RESULT");
        priorityWatchdog.restart();
        priorityProcess.exec(["/usr/bin/python3","-B",path,"--request",JSON.stringify(priorityRequest)]);
        return true;
    }
    function finishPriority() {
        if (!priorityRequest || !priorityExited || !priorityOutDone || !priorityErrDone) return;
        priorityWatchdog.stop();
        const req=priorityRequest;
        if (req.resource==="groupLimit") {
            const valid=!priorityTimedOut && priorityExitCode===0 && priorityExitStatus===0 && !priorityErrors.trim();
            finishGroupTransport(req,valid ? priorityOutput : null);
            return;
        }
        const k=Priority.key(req.pid,req.startTicks,req.comm);
        const isAffinity=req.resource==="affinity";
        const isIo=req.resource==="ioPriority";
        const label=isIo ? "I/O PRIORITY" : isAffinity ? "AFFINITY" : "PRIORITY";
        const prior=(isIo ? ioPriorityRecords : isAffinity ? affinityRecords : priorityRecords)[k] || null;
        const valid=!priorityTimedOut && priorityExitCode===0 && priorityExitStatus===0 && !priorityErrors.trim();
        const record=isIo ? IoPriority.consume(prior,req,valid ? priorityOutput : null)
            : isAffinity ? Affinity.consume(prior,req,valid ? priorityOutput : null)
            : Priority.consume(prior,req,valid ? priorityOutput : null);
        if (isIo) ioPriorityRecords=Object.assign({},ioPriorityRecords,{[k]:record});
        else if (isAffinity) affinityRecords=Object.assign({},affinityRecords,{[k]:record});
        else priorityRecords=Object.assign({},priorityRecords,{[k]:record});
        priorityRequest=null;
        finishRequest(label+(record.state==="unknown" ? " OUTCOME OR OWNERSHIP UNKNOWN // NO RETRY"
            : record.state==="unavailable" ? " EVIDENCE UNAVAILABLE // REFUSED"
            : req.operation==="capture" ? (record.state==="managed"
                ? " // SAVED ORIGINAL RECOVERED" : " // ORIGINAL OBSERVED")
            : " // KERNEL AND JOURNAL VERIFIED"));
        if (req.operation!=="capture") refreshOwner.restart();
    }
    Timer {
        id: priorityWatchdog
        interval: 5000
        repeat: false
        onTriggered: {
            gate.priorityTimedOut=true;
            gate.feedback=(gate.priorityRequest && gate.priorityRequest.resource==="groupLimit"
                ? "GROUP LIMIT" : gate.priorityRequest && gate.priorityRequest.resource==="ioPriority"
                ? "I/O PRIORITY" : gate.priorityRequest && gate.priorityRequest.resource==="affinity"
                ? "AFFINITY" : "PRIORITY")+" TIMEOUT // DRAINING";
            priorityProcess.running=false;
            gate.finishPriority();
        }
    }
    Process {
        id: priorityProcess
        stdout: StdioCollector {
            onStreamFinished: {
                gate.priorityOutput=String(text || "");
                gate.priorityOutDone=true;
                gate.finishPriority();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                gate.priorityErrors=String(text || "");
                gate.priorityErrDone=true;
                gate.finishPriority();
            }
        }
        onExited: function(code,status) {
            gate.priorityExitCode=code;
            gate.priorityExitStatus=status;
            gate.priorityExited=true;
            gate.finishPriority();
        }
    }

    function exactRow(pid, startTicks, name) {
        if (!Array.isArray(ownerRows) || !Number.isSafeInteger(pid)
                || pid <= 1 || !Number.isSafeInteger(startTicks)
                || startTicks <= 0 || typeof name !== "string" || !name)
            return null;
        for (let i = 0; i < ownerRows.length; i++) {
            const row = ownerRows[i];
            if (!row || row._taskRecord !== true)
                continue;
            if (row.pid === pid && row.startTicks === startTicks
                    && String(row.comm || "") === name)
                return row;
        }
        return null;
    }

    function isProtected(pid, startTicks, name) {
        const row = exactRow(pid, startTicks, name);
        return row ? safetyOwner.requiresDangerUnlock(row) : true;
    }

    function actionLockKind(action) {
        if (action === "freeze" || action === "resume") return "freeze";
        if (action === "restart") return "restart";
        if (action === "limit") return "limit";
        if (action === "end" || action === "kill") return "kill";
        return "";
    }

    function isUnlocked(pid, startTicks, name, action) {
        const row = exactRow(pid, startTicks, name);
        if (!row) return false;
        if (!safetyOwner.requiresDangerUnlock(row)) return true;
        const kind = actionLockKind(action);
        if (!kind) return false;
        return safetyOwner.dangerActionUnlocked(row, kind);
    }

    function currentLimitPercent(pid, startTicks, name) {
        const row = exactRow(pid, startTicks, name);
        return row ? Math.round(presentationOwner.limitPercent(row)) : 100;
    }

    function currentLimitStatus(pid, startTicks, name) {
        const row = exactRow(pid,startTicks,name);
        return row ? presentationOwner.limitResultFor(row).message : "LIMIT IDENTITY UNAVAILABLE";
    }

    function prepareLimitMiB(pid, startTicks, name, mib) {
        if (typeof mib !== "number" || !isFinite(mib) || mib <= 0)
            return false;
        if (!prepare(pid,startTicks,name,"limit",0))
            return false;
        pending = Object.assign({},pending,{mib:mib});
        return true;
    }

    function toggleOneShotUnlock(pid, startTicks, name) {
        const row = exactRow(pid, startTicks, name);
        if (!row || busy || pending || bulkBlocked || !safetyOwner.requiresDangerUnlock(row))
            return false;
        safetyOwner.toggleDangerUnlock(row); // existing AppControl safety state
        feedback = safetyOwner.dangerUnlocked(row)
                   ? "PROTECTED TARGET // UNLOCKED ONCE"
                   : "PROTECTED TARGET // LOCKED";
        return true;
    }

    function prepare(pid, startTicks, name, action, percent) {
        if (busy || pending || bulkBlocked) { feedback = "AN ACTION IS ALREADY PENDING"; return false; }
        const row = exactRow(pid, startTicks, name);
        if (!row) { feedback = "STALE PROCESS IDENTITY // SELECT AGAIN"; return false; }
        if (["freeze","resume","end","restart","limit"].indexOf(action) === -1) {
            feedback = "UNSUPPORTED ACTION"; return false;
        }
        if (action === "limit" && (limitsOwner.applyLoading || limitsOwner.queuedRequest
                || limitsOwner.limitStateFor(row) === "unknown")) {
            feedback = "LIMIT BUSY OR OWNERSHIP UNKNOWN // REFUSED";
            return false;
        }
        if (action === "limit"
                && (typeof percent !== "number" || !isFinite(percent)
                    || percent < 0 || percent > 100)) {
            feedback = "INVALID LIMIT"; return false;
        }
        if (action === "freeze" && presentationOwner.isFrozen(row)) {
            feedback = "ALREADY STOPPED"; return false;
        }
        if (action === "resume" && !presentationOwner.isFrozen(row)) {
            feedback = "NOT STOPPED"; return false;
        }
        const key = actionLockKind(action);
        if (safetyOwner.requiresDangerUnlock(row)
                && !safetyOwner.dangerActionUnlocked(row, key)) {
            feedback = "PROTECTED PROCESS // UNLOCK ONCE FIRST"; return false;
        }
        const request={pid:pid,startTicks:startTicks,name:name,action:action,
                       percent:action==="limit"?Math.round(percent):0};
        if(action==="restart"&&Support.matchingService(appSupportObservation,pid,startTicks,name)){
            const receipt=Support.reviewReceipt(appSupportObservation,Date.now(),pid,startTicks,name);
            if(!receipt){
                feedback="GTK SERVICE // FRESH EXACT REQUEST OWNER EVIDENCE REQUIRED";return false;
            }
            request.serviceRecovery=receipt;
            request.serviceApps=appSupportObservation.apps.map(app=>app.label);
        }
        pending=request;
        feedback=request.serviceRecovery?"REVIEW GTK SERVICE RECOVERY // NOT EXECUTED":"REVIEW AND CONFIRM // NOT EXECUTED";
        return true;
    }

    function cancel() {
        if (busy) return false;
        if (pending) {
            const row = exactRow(pending.pid,pending.startTicks,pending.name);
            if (row && pending.action!=="priority" && pending.action!=="affinity" && pending.action!=="ioPriority" && pending.action!=="groupLimit")
                safetyOwner.relockDangerAction(row,
                    actionLockKind(pending.action));
        }
        pending = null;
        clearGroupReview();
        feedback = "CANCELLED // NO ACTION";
        return true;
    }

    function confirm() {
        if (!pending || busy || bulkBlocked) return false;
        const req = pending;
        const row = exactRow(req.pid,req.startTicks,req.name);
        if (!row) { pending=null; feedback="PROCESS CHANGED // REFUSED"; return false; }
        if (req.action==="priority") return confirmPriority(req);
        if (req.action==="affinity") return confirmAffinity(req);
        if (req.action==="ioPriority") return confirmIoPriority(req);
        if (req.action==="groupLimit") return confirmGroupLimit(req);
        const kind = actionLockKind(req.action);
        if (!kind) { pending=null; feedback="UNSUPPORTED ACTION"; return false; }
        if (safetyOwner.requiresDangerUnlock(row)
                && !safetyOwner.dangerActionUnlocked(row,kind)) {
            pending=null; feedback="SAFETY LOCK RE-ENGAGED // REFUSED"; return false;
        }
        probeReply = "";
        probeExited = false;
        probeStdoutDone = false;
        probeExitStatus = -1;
        probeExitCode = -1;
        busy = true;
        feedback = "VERIFYING PROCESS START IDENTITY";
        identityProbe.exec([
            "/usr/bin/python3", "-c",
            "import sys\n"
            + "pid=int(sys.argv[1]); born=int(sys.argv[2]); comm=sys.argv[3]\n"
            + "try:\n"
            + " data=open('/proc/%d/stat'%pid,encoding='utf-8').read().strip()\n"
            + " pos=data.rfind(')'); actual=data[data.index('(')+1:pos]\n"
            + " fields=data[pos+2:].split()\n"
            + " print('MATCH' if actual==comm and int(fields[19])==born else 'STALE')\n"
            + "except Exception: print('STALE')\n",
            String(req.pid), String(req.startTicks), req.name
        ]);
        return true;
    }

    function maybeFinishProbe() {
        if (busy && !signalDispatchActive && !limitDispatchSerial && probeExited && probeStdoutDone) {
            probeExited = false;
            finishProbe(probeExitStatus === 0 ? probeExitCode : -1);
        }
    }

    function finishProbe(exitCode) {
        const req = pending;
        if (!req || exitCode !== 0 || probeReply.trim() !== "MATCH") {
            finishRequest("PROCESS IDENTITY NOT VERIFIED // NO ACTION");
            return;
        }
        const row = exactRow(req.pid,req.startTicks,req.name);
        if (!row || bulkBlocked) {
            finishRequest("PROCESS OR ACTION STATE CHANGED // REFUSED");
            return;
        }
        const kind = actionLockKind(req.action);
        if (!kind || (safetyOwner.requiresDangerUnlock(row)
                && !safetyOwner.dangerActionUnlocked(row,kind))) {
            finishRequest("SAFETY LOCK LOST // REFUSED");
            return;
        }
        if (req.action === "freeze" || req.action === "resume" || req.action === "end") {
            if (req.action === "freeze" && presentationOwner.isFrozen(row)) {
                finishRequest("ALREADY STOPPED"); return;
            }
            if (req.action === "resume" && !presentationOwner.isFrozen(row)) {
                finishRequest("NOT STOPPED"); return;
            }
            const sig = req.action === "freeze" ? "-STOP" : req.action === "resume" ? "-CONT" : "-TERM";
            const command = controlOwner.identitySignalCommand(req.pid,req.startTicks,req.name,sig);
            if (!command.length) { finishRequest("REQUEST REJECTED"); return; }
            safetyOwner.relockDangerAction(row,kind);
            signalDispatchActive = true;
            feedback = "DISPATCHING IDENTITY-BOUND SIGNAL";
            signalDispatch.exec(command);
            return;
        }
        if (req.action === "restart") {
            const command = req.serviceRecovery
                ? controlOwner.identityManagedServiceRestartCommand(req.serviceRecovery)
                : controlOwner.identityRestartCommand(req.pid,req.startTicks,req.name);
            if (!command.length) { finishRequest("REQUEST REJECTED"); return; }
            safetyOwner.relockDangerAction(row,kind);
            signalDispatchActive = true;
            feedback = req.serviceRecovery?"GTK FILE PICKER // VERIFYING CURRENT SERVICE AND REQUEST OWNERS"
                :"RESTART // WAITING FOR ORIGINAL EXIT";
            signalDispatch.exec(command);
            return;
        }
        if (req.action === "limit") {
            if (limitsOwner.applyLoading || limitsOwner.queuedRequest
                    || limitsOwner.limitStateFor(row) === "unknown") {
                safetyOwner.relockDangerAction(row,kind);
                finishRequest("LIMIT BUSY OR OWNERSHIP UNKNOWN // REFUSED");
                return;
            }
            limitDispatchSerial = limitsOwner.requestSerial + 1;
            feedback = "LIMIT // VERIFYING KERNEL RESULT";
            const admitted = req.mib !== undefined
                ? presentationOwner.setLimitMiB(req.mib,row,gate)
                : presentationOwner.setLimitPercent(req.percent,row,gate);
            safetyOwner.relockDangerAction(row,kind);
            if (!admitted) {
                limitDispatchSerial = 0;
                finishRequest("LIMIT REQUEST REFUSED // " + limitsOwner.applyError);
            }
            return;
        }
        finishRequest("UNSUPPORTED ACTION // REFUSED");
    }

    property bool signalDispatchActive: false

    function finishLimit(result) {
        const req = pending;
        if (!busy || !limitDispatchSerial || !req || req.action !== "limit" || !result
                || result.serial !== limitDispatchSerial || result.pid !== req.pid
                || result.startTicks !== req.startTicks || result.name !== req.name)
            return false;
        limitDispatchSerial = 0;
        finishRequest(result.message);
        refreshOwner.restart();
        return true;
    }

    Connections {
        target: gate.limitsOwner
        function onLimitCompleted(result) { gate.finishLimit(result); }
    }

    function finishRequest(message) {
        feedback = message;
        pending = null;
        busy = false;
    }

    function finishSignal(exitCode, exitStatus) {
        if (!signalDispatchActive) return;
        signalDispatchActive = false;
        const req = pending;
        if(req&&req.action==="restart"&&req.serviceRecovery){
            if(exitStatus!==0)finishRequest("GTK SERVICE RECOVERY OUTCOME UNKNOWN // NO RETRY");
            else if(exitCode===0)finishRequest("GTK SERVICE RESTARTED // NEW OWNER VERIFIED // NO PENDING REQUESTS");
            else if(exitCode===6)finishRequest("GTK SERVICE RESTARTED // NEW OWNER VERIFIED // REQUESTS REMAIN");
            else if(exitCode===7)finishRequest("GTK SERVICE RESTARTED // NEW OWNER VERIFIED // PENDING COUNT UNKNOWN");
            else if(exitCode===2)finishRequest("GTK SERVICE OR REQUEST EVIDENCE CHANGED // NO RESTART");
            else if(exitCode===4)finishRequest("GTK MANAGER REQUEST ACCEPTED // NEW BACKEND NOT VERIFIED");
            else finishRequest("GTK SERVICE RECOVERY OUTCOME UNKNOWN // NO RETRY");
            refreshOwner.restart();
            return;
        }
        if (req && req.action === "restart") {
            if (exitStatus !== 0)
                finishRequest("RESTART OUTCOME UNKNOWN // VERIFY OWNER STATE");
            else if (exitCode === 0)
                finishRequest("RESTART // ORIGINAL EXIT OBSERVED // LAUNCH ACCEPTED");
            else if (exitCode === 2)
                finishRequest("RESTART CAPTURE REFUSED // NO SIGNAL");
            else if (exitCode === 3)
                finishRequest("RESTART TIMEOUT // NO REPLACEMENT LAUNCHED");
            else if (exitCode === 4)
                finishRequest("ORIGINAL EXITED // REPLACEMENT LAUNCH FAILED");
            else if (exitCode === 5)
                finishRequest("RESTART SIGNAL REFUSED // NO REPLACEMENT LAUNCHED");
            else
                finishRequest("RESTART OUTCOME UNKNOWN // VERIFY OWNER STATE");
            refreshOwner.restart();
            return;
        }
        if (req && exitCode === 0 && exitStatus === 0) {
            const row = exactRow(req.pid,req.startTicks,req.name);
            if (row && (req.action === "freeze" || req.action === "resume"))
                presentationOwner.markFrozen(row,req.action === "freeze");
            finishRequest(req.action.toUpperCase() + " // SIGNAL ACCEPTED // VERIFY OWNER STATE");
        } else {
            finishRequest("SIGNAL FAILED OR TARGET CHANGED // VERIFY OWNER STATE");
        }
        refreshOwner.restart();
    }

    Process {
        id: signalDispatch
        onExited: function(exitCode, exitStatus) {
            gate.finishSignal(exitCode, exitStatus);
        }
    }

    Process {
        id: identityProbe
        stdout: StdioCollector {
            onStreamFinished: {
                gate.probeReply = String(text || "");
                gate.probeStdoutDone = true;
                gate.maybeFinishProbe();
            }
        }
        onExited: function(exitCode, exitStatus) {
            gate.probeExited = true;
            gate.probeExitCode = exitCode;
            gate.probeExitStatus = exitStatus;
            gate.maybeFinishProbe();
        }
    }
}
