import QtQuick
import Quickshell
import "services/kill" as KillBackend
import "services/system"

// Production shared gateway, real helper, disposable same-user process only.
ShellRoot {
    id: smoke
    readonly property bool armed: Quickshell.env("POST_APOLLO_CPU_KILL_SMOKE") === "CI_DISPOSABLE_ONLY"
    readonly property var identity: JSON.parse(Quickshell.env("POST_APOLLO_KILL_PRIORITY_CHILD") || "null")
    property var rows: []
    property int phase: 0
    property int ticks: 0
    property bool done: false
    property int original: 0
    property int requested: 0
    property var baseline: null
    property var originalMask: []
    property var affinityBaseline: null
    property var narrowMask: []
    property var ioBaseline: null
    property int ioOriginal: -1
    property int ioTarget: -1
    function ioRecord() { return gate.ioPriorityRecordFor(identity[0],identity[1],identity[2]); }
    function captureIo() { return gate.captureIoPriority(identity[0],identity[1],identity[2]); }
    function prepareIo(operation,value) { return gate.prepareIoPriority(identity[0],identity[1],identity[2],operation,value); }
    function affinityRecord() { return gate.affinityRecordFor(identity[0],identity[1],identity[2]); }
    function captureMask() { return gate.captureAffinity(identity[0],identity[1],identity[2]); }
    function prepareMask(operation,cpus) { return gate.prepareAffinity(identity[0],identity[1],identity[2],operation,cpus); }
    function row(birth,name) {
        return {_taskRecord:true,pid:identity[0],startTicks:birth,comm:name,user:"ci-child"};
    }
    function record() {
        return gate.priorityRecordFor(identity[0],identity[1],identity[2]);
    }
    function capture() { return gate.capturePriority(identity[0],identity[1],identity[2]); }
    function prepare(operation,value) {
        return gate.preparePriority(identity[0],identity[1],identity[2],operation,value);
    }
    function check(ok,label) {
        if (ok) return true;
        console.error("KILL_PRIORITY_NATIVE_FAIL " + label + " // " + gate.feedback);
        done=true;
        Qt.quit();
        return false;
    }
    function pass(label) {
        console.log("KILL_PRIORITY_NATIVE_PASS " + label);
        phase=5;
    }
    TaskSafety { id: safety }
    QtObject {
        id: limits
        property bool applyLoading: false
        property var queuedRequest: null
        signal limitCompleted(var result)
    }
    Timer { id: refresh; interval: 10; repeat: false }
    KillBackend.AppControlHubActionGate {
        id: gate
        ownerRows: smoke.rows
        safetyOwner: safety
        presentationOwner: null
        controlOwner: null
        limitsOwner: limits
        refreshOwner: refresh
    }
    Timer {
        interval: 50
        repeat: true
        running: smoke.armed && !smoke.done
        onTriggered: {
            if (++smoke.ticks>350) { smoke.check(false,"bounded lifecycle"); return; }
            if (smoke.phase===0) {
                if (!smoke.check(smoke.identity && smoke.identity.length===3 && !gate.busy
                    && !smoke.capture() && !gate.confirm(),"no implicit dispatch or absent target")) return;
                smoke.rows=[smoke.row(smoke.identity[1],"sway")];
                if (!smoke.check(!gate.capturePriority(smoke.identity[0],smoke.identity[1],"sway"),
                    "protected target rejected before helper")) return;
                smoke.rows=[smoke.row(smoke.identity[1],smoke.identity[2])];
                gate.bulkBlocked=true;
                if (!smoke.check(!smoke.capture(),"bulk exclusion")) return;
                gate.bulkBlocked=false;
                limits.applyLoading=true;
                if (!smoke.check(!smoke.capture(),"limit exclusion")) return;
                limits.applyLoading=false;
                if (!smoke.check(!smoke.prepare("apply",5) && smoke.capture() && gate.busy
                    && !smoke.capture() && !gate.confirm(),"explicit capture and busy exclusion")) return;
                smoke.phase=1;
            } else if (smoke.phase===1 && !gate.busy) {
                const rec=smoke.record();
                if (!smoke.check(rec && rec.state==="observed" && rec.current.uid>0
                    && rec.original===rec.current.nice && gate.priorityRequest===null
                    && gate.pending===null,"real unprivileged original capture")) return;
                smoke.baseline=JSON.stringify(rec);
                smoke.original=rec.original;
                smoke.rows=[smoke.row(smoke.identity[1]+1,smoke.identity[2])];
                if (!smoke.check(gate.capturePriority(smoke.identity[0],smoke.identity[1]+1,smoke.identity[2]),
                    "stale birth reaches real helper")) return;
                smoke.phase=2;
            } else if (smoke.phase===2 && !gate.busy) {
                const stale=gate.priorityRecordFor(smoke.identity[0],smoke.identity[1]+1,smoke.identity[2]);
                if (!smoke.check(stale && stale.state==="unavailable"
                    && JSON.stringify(smoke.record())===smoke.baseline,"stale reply isolated from original")) return;
                smoke.rows=[smoke.row(smoke.identity[1],smoke.identity[2])];
                const soft=smoke.record().current.soft;
                const candidate=[smoke.original+1,smoke.original-1].find(n=>n>=-20 && n<=19
                    && soft>=1 && soft<=40 && Math.min(n,smoke.original)>=20-soft);
                if (candidate===undefined) {
                    const impossible=smoke.original<19 ? smoke.original+1 : smoke.original-1;
                    if (!smoke.check(!smoke.prepare("apply",impossible) && !gate.pending
                        && !gate.busy && !gate.confirm(),"irreversible request refused before mutation")) return;
                    smoke.pass("REFUSAL_ONLY");
                    return;
                }
                smoke.requested=candidate;
                if (!smoke.check(smoke.prepare("apply",candidate) && !gate.busy
                    && gate.pending.target===candidate && gate.cancel() && !gate.pending,
                    "review cancellation dispatches nothing")) return;
                if (!smoke.check(smoke.prepare("apply",candidate) && gate.confirm()
                    && gate.busy && !gate.confirm(),"single confirmed dispatch")) return;
                smoke.phase=3;
            } else if (smoke.phase===3 && !gate.busy) {
                const rec=smoke.record();
                if (!smoke.check(rec && rec.state==="managed" && rec.original===smoke.original
                    && rec.current.nice===smoke.requested && !gate.pending,"real apply readback")) return;
                if (!smoke.check(smoke.prepare("restore",smoke.original) && gate.confirm(),"explicit restore")) return;
                smoke.phase=4;
            } else if (smoke.phase===4 && !gate.busy) {
                if (!smoke.check(JSON.stringify(smoke.record())===smoke.baseline && !gate.pending,
                    "real original restoration readback")) return;
                smoke.pass("ROUNDTRIP");
            } else if (smoke.phase===5 && !gate.busy) {
                gate.bulkBlocked=true;
                if (!smoke.check(!smoke.captureMask(),"affinity bulk exclusion")) return;
                gate.bulkBlocked=false;
                if (!smoke.check(!smoke.prepareMask("apply",[0]) && smoke.captureMask()
                    && gate.busy && !smoke.capture() && !smoke.captureMask(),
                    "affinity capture shares priority busy gate")) return;
                smoke.phase=6;
            } else if (smoke.phase===6 && !gate.busy) {
                const rec=smoke.affinityRecord();
                if (!smoke.check(rec && rec.state==="observed" && rec.original.length>=2
                    && JSON.stringify(rec.original)===JSON.stringify(rec.current.cpus),
                    "real affinity mask with at least two CPUs")) return;
                smoke.originalMask=rec.original.slice();
                smoke.narrowMask=[rec.original[rec.original.length-1]];
                smoke.affinityBaseline=JSON.stringify(rec);
                if (!smoke.check(!smoke.prepareMask("apply",[]) &&
                    !smoke.prepareMask("apply",[1048576]) &&
                    smoke.prepareMask("apply",smoke.narrowMask) && gate.cancel()
                    && JSON.stringify(smoke.affinityRecord())===smoke.affinityBaseline,
                    "invalid masks refused and review cancellation does not dispatch")) return;
                if (!smoke.check(smoke.prepareMask("apply",smoke.narrowMask) && gate.confirm()
                    && gate.busy && !gate.confirm() && !smoke.capture(),
                    "one affinity dispatch excludes priority")) return;
                smoke.phase=7;
            } else if (smoke.phase===7 && !gate.busy) {
                const rec=smoke.affinityRecord();
                if (!smoke.check(rec && rec.state==="managed"
                    && JSON.stringify(rec.current.cpus)===JSON.stringify(smoke.narrowMask)
                    && JSON.stringify(rec.original)===JSON.stringify(smoke.originalMask)
                    && !gate.pending,"actual narrowed mask verified")) return;
                if (!smoke.check(smoke.captureMask(),"explicit fresh helper capture")) return;
                smoke.phase=8;
            } else if (smoke.phase===8 && !gate.busy) {
                const rec=smoke.affinityRecord();
                if (!smoke.check(rec && rec.state==="managed"
                    && JSON.stringify(rec.original)===JSON.stringify(smoke.originalMask)
                    && smoke.prepareMask("restore",smoke.originalMask) && gate.confirm(),
                    "recover original and review restore")) return;
                smoke.phase=9;
            } else if (smoke.phase===9 && !gate.busy) {
                if (!smoke.check(JSON.stringify(smoke.affinityRecord())===smoke.affinityBaseline
                    && JSON.stringify(smoke.record())===smoke.baseline && !gate.pending,
                    "restore mask and preserve independent priority record")) return;
                console.log("KILL_AFFINITY_NATIVE_PASS ROUNDTRIP");
                smoke.phase=10;
            } else if (smoke.phase===10 && !gate.busy) {
                gate.bulkBlocked=true;
                if (!smoke.check(!smoke.captureIo(),"I/O bulk exclusion")) return;
                gate.bulkBlocked=false;
                if (!smoke.check(!smoke.prepareIo("apply",16389) && smoke.captureIo()
                    && gate.busy && !smoke.captureMask() && !smoke.capture(),
                    "I/O capture shares resource busy gate")) return;
                smoke.phase=11;
            } else if (smoke.phase===11 && !gate.busy) {
                const rec=smoke.ioRecord();
                if (!smoke.check(rec && rec.state==="observed" && rec.original===rec.current.raw,
                    "real I/O original captured")) return;
                smoke.ioOriginal=rec.original;
                smoke.ioTarget=rec.original===16389 ? 24576 : 16389;
                smoke.ioBaseline=JSON.stringify(rec);
                if (!smoke.check(!smoke.prepareIo("apply",8192) && !smoke.prepareIo("apply",0)
                    && smoke.prepareIo("apply",smoke.ioTarget) && gate.cancel()
                    && JSON.stringify(smoke.ioRecord())===smoke.ioBaseline,
                    "realtime and default apply refused, cancel does not dispatch")) return;
                if (!smoke.check(smoke.prepareIo("apply",smoke.ioTarget) && gate.confirm()
                    && gate.busy && !gate.confirm() && !smoke.captureMask(),
                    "single I/O confirmation excludes other resources")) return;
                smoke.phase=12;
            } else if (smoke.phase===12 && !gate.busy) {
                const rec=smoke.ioRecord();
                if (!smoke.check(rec && rec.state==="managed" && rec.current.raw===smoke.ioTarget
                    && rec.original===smoke.ioOriginal && !gate.pending && smoke.captureIo(),
                    "kernel I/O apply and fresh helper capture")) return;
                smoke.phase=13;
            } else if (smoke.phase===13 && !gate.busy) {
                const rec=smoke.ioRecord();
                if (!smoke.check(rec && rec.state==="managed" && rec.original===smoke.ioOriginal
                    && smoke.prepareIo("restore",smoke.ioOriginal) && gate.confirm(),
                    "explicit exact original I/O restore")) return;
                smoke.phase=14;
            } else if (smoke.phase===14 && !gate.busy) {
                if (!smoke.check(JSON.stringify(smoke.ioRecord())===smoke.ioBaseline
                    && JSON.stringify(smoke.affinityRecord())===smoke.affinityBaseline
                    && JSON.stringify(smoke.record())===smoke.baseline && !gate.pending,
                    "I/O restoration preserves independent CPU records")) return;
                console.log("KILL_IO_PRIORITY_NATIVE_PASS ROUNDTRIP");
                smoke.done=true;
                Qt.quit();
            }
        }
    }
    Component.onCompleted: if (!armed) Qt.quit()
}
