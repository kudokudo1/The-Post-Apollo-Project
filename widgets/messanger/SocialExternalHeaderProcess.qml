import QtQuick
import Quickshell
import Quickshell.Io
import "SocialExternalHeaderPolicy.js" as Policy

// Explicit one-session process adapter. Not instantiated by MessagingW yet.
// Caller must independently exclude the existing live geometry helper.
Item {
    id: root
    visible: false
    readonly property string phase: sessionPhase
    readonly property var layout: owner.layout
    readonly property bool maySwitch: sessionPhase === "DONE"
    readonly property int heartbeatCount: renewals
    property int operationDeadlineMs: 3000
    property int receiptLeaseMs: 350
    property int heartbeatIntervalMs: 100
    signal recoveryRequired(string reason)

    property string sessionPhase: "NEW"
    property var expected: null
    property var pending: null
    property bool leaving: false
    property bool finishAcknowledged: false
    property int renewals: 0

    function copy(v) { return JSON.parse(JSON.stringify(v)); }
    function sameIds(s) {
        return !!s && !!expected && ["epoch","requestId","hostId","guestId","rail","inset"].every(k=>s[k]===expected[k]);
    }
    function envelope(s, seq) {
        return {epoch:s.epoch,requestId:s.requestId,hostId:s.hostId,guestId:s.guestId,
            rail:s.rail,inset:s.inset,host:copy(s.host),guest:copy(s.guest),sequence:seq};
    }
    function hold(reason) {
        if (sessionPhase === "HOLD") return;
        sessionPhase = "HOLD";
        timer.stop();
        pending = null;
        owner.invalidate(reason);
        // Closing the pipe cannot imply rollback. A mutation may have landed.
        if (helper.running) helper.running = false;
        recoveryRequired(reason);
    }
    function send(op, e) {
        if (!helper.running || pending !== null || sessionPhase === "HOLD") {
            hold("process channel unavailable");
            return false;
        }
        pending = {operation:op, epoch:e.epoch, requestId:e.requestId, sequence:e.sequence};
        timer.restart();
        helper.write(JSON.stringify({op:"headerOwner",operation:op,envelope:e})+"\n");
        return true;
    }
    function start(s) {
        if (sessionPhase !== "NEW" || !s || !Number.isSafeInteger(s.epoch) || s.epoch<=0
                || !Number.isSafeInteger(s.requestId) || s.requestId<=0
                || Policy.layout(Object.assign({},s,{requested:false,ack:null})).state !== "V1"
                || !Policy.project(s.host,s.rail,s.inset,56)) return false;
        expected=copy(s);
        sessionPhase="STARTING";
        timer.restart();
        helper.running=true;
        return true;
    }
    function leave() {
        if (sessionPhase === "DONE") return true;
        if (sessionPhase === "NEW" || sessionPhase === "HOLD") return false;
        leaving=true;
        if (sessionPhase === "OWNING") owner.leave();
        return false;
    }
    function finish(s) {
        sessionPhase="FINISHING";
        send("finish",envelope(s,++owner.serial));
    }
    function packet(raw) {
        if (sessionPhase === "HOLD" || sessionPhase === "DONE") return;
        let r;
        try { r=JSON.parse(String(raw)); }
        catch(e) { hold("invalid helper JSON"); return; }
        if (!r || r.event!=="headerOwnerReply" || !pending
                || r.operation!==pending.operation || r.epoch!==pending.epoch
                || r.requestId!==pending.requestId || r.sequence!==pending.sequence) {
            hold("uncorrelated helper response");
            return;
        }
        const op=pending.operation;
        pending=null;
        timer.stop();
        if (op==="establish") {
            if (r.ok!==true || !sameIds(r.sample)
                    || Policy.layout(Object.assign({},r.sample,{requested:false,ack:null})).state!=="V1") {
                hold("legacy establishment refused"); return;
            }
            owner.serial=r.sequence;
            if (leaving) finish(r.sample);
            else {
                sessionPhase="OWNING";
                if (!owner.begin(r.sample)) hold("owner begin refused");
            }
        } else if (op==="finish") {
            if (r.ok!==true) { hold("finish refused"); return; }
            finishAcknowledged=true;
            timer.restart(); // require normal process exit too
        } else {
            if (r.ok===true && !sameIds(r.sample)) { hold("owner identity changed"); return; }
            const accepted=owner.reply(r);
            if (sessionPhase==="HOLD") return;
            if (op==="heartbeat" && accepted) renewals++;
            if (owner.phase==="IDLE") {
                if (r.legacyReturned!==true || !sameIds(r.sample)) {
                    hold("legacy ownership not returned"); return;
                }
                finish(r.sample);
            } else if (!accepted) hold("owner response refused");
        }
    }
    SocialExternalHeaderOwner {
        id: owner
        deadlineMs: root.operationDeadlineMs
        receiptLeaseMs: root.receiptLeaseMs
        onOperationRequested: function(op, e) { root.send(op,e); }
        onRecoveryRequired: function(reason) { root.hold(reason); }
    }
    Process {
        id: helper
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("widgets/messanger/DiscordGeometry.py"),"--owner-session"]
        stdinEnabled: true
        onStarted: {
            if (root.sessionPhase !== "STARTING") { root.hold("unexpected process start"); return; }
            root.sessionPhase="ESTABLISHING";
            root.send("establish",root.envelope(root.expected,1));
        }
        stdout: SplitParser {
            onRead: function(data) { root.packet(data); }
        }
        stderr: SplitParser {
            onRead: function(data) { /* never echo raw transport contents */ }
        }
        onExited: function(exitCode, exitStatus) {
            if (root.sessionPhase==="FINISHING" && root.finishAcknowledged && exitCode===0 && exitStatus===0) {
                timer.stop();
                root.sessionPhase="DONE";
            } else if (root.sessionPhase!=="HOLD") root.hold("unexpected helper exit");
        }
    }
    Timer {
        id: timer
        interval: Math.max(1,root.operationDeadlineMs)
        onTriggered: root.hold("process operation timeout")
    }
    Timer {
        interval: Math.max(1,root.heartbeatIntervalMs)
        repeat: true
        running: root.sessionPhase==="OWNING"
        onTriggered: owner.requestHeartbeat()
    }
}
