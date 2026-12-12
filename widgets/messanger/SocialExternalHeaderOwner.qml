import QtQuick
import "SocialExternalHeaderPolicy.js" as Policy

// Candidate owner. Transport executes only the explicit, correlated
// operationRequested intents. No provider launch, focus or Sway IPC here.
// The production owner must gate every context switch until released.
Item {
    id: root
    visible: false
    property int deadlineMs: 1500
    property int receiptLeaseMs: 350
    readonly property string phase: machinePhase
    readonly property var layout: Policy.layout(presentationSample)
    readonly property bool maySwitch: machinePhase === "IDLE"
    signal operationRequested(string operation, var envelope)
    signal recoveryRequired(string reason)

    property string machinePhase: "IDLE"
    property var transaction: null
    property var observation: null
    property var receipt: null
    property var presentationSample: null
    property bool leaving: false
    property double serial: 0
    property double pendingSerial: 0
    property string pendingOperation: ""
    property double lastRequest: 0
    property double lastEpoch: 0

    function clone(value) { return JSON.parse(JSON.stringify(value)); }
    function validId(v) { return Number.isSafeInteger(v) && v > 0; }
    function sameContext(s) {
        return !!s && !!transaction && s.open === true && s.external === true
            && s.phone !== true && s.settings !== true && s.publisher !== true
            && s.epoch === transaction.epoch && s.requestId === transaction.requestId
            && s.hostId === transaction.hostId && s.guestId === transaction.guestId
            && s.rail === transaction.rail && s.inset === transaction.inset
            && s.hostVisible === true && s.guestVisible === true
            && s.hostShell === "xdg_shell" && s.guestShell === "xdg_shell";
    }
    function sampleFor(s, v2, ack) {
        return Object.assign({}, s, {requested:v2, ack:ack});
    }
    function exactSlot(s, v2) {
        if (!sameContext(s)) return false;
        const guest = Policy.project(s.host,s.rail,s.inset,v2?56:0);
        return !!guest && Policy.exact(guest,s.guest);
    }
    function hide() {
        lease.stop();
        presentationSample = null;
        receipt = null;
    }
    function fail(reason) {
        hide();
        deadline.stop();
        pendingOperation = "";
        machinePhase = "HOLD";
        recoveryRequired(reason);
    }
    function send(op, next) {
        hide();
        machinePhase = next;
        pendingOperation = op;
        pendingSerial = ++serial;
        deadline.restart();
        operationRequested(op, {
            epoch:transaction.epoch, requestId:transaction.requestId,
            sequence:pendingSerial, hostId:transaction.hostId, guestId:transaction.guestId,
            rail:transaction.rail, inset:transaction.inset,
            host:clone(observation.host),
            guest:clone(observation.guest)
        });
    }
    function begin(s) {
        if (machinePhase !== "IDLE" || !s || !validId(s.epoch) || !validId(s.requestId)
                || s.epoch < lastEpoch
                || (s.epoch === lastEpoch && s.requestId <= lastRequest))
            return false;
        if (Policy.layout(sampleFor(s,false,null)).state !== "V1"
                || !Policy.project(s.host,s.rail,s.inset,56))
            return false;
        transaction = clone(s);
        observation = clone(s);
        lastEpoch = s.epoch;
        lastRequest = s.requestId;
        leaving = false;
        send("probe","PROBING");
        return true;
    }
    function idle() {
        hide();
        deadline.stop();
        pendingOperation = "";
        transaction = null;
        observation = null;
        leaving = false;
        machinePhase = "IDLE";
    }
    // The owner calls this before close, popup, provider change or switch.
    // The actual switch is deferred until maySwitch is true. A forced
    // disappearance or changed context instead uses invalidate().
    function leave() {
        if (machinePhase === "IDLE") return true;
        if (machinePhase === "HOLD") return false;
        leaving = true;
        hide();
        if (machinePhase === "ACTIVE" && pendingOperation === "")
            send("revoke","REVOKING");
        return false;
    }
    function invalidate(reason) {
        if (machinePhase !== "IDLE")
            fail(reason || "context lost");
    }
    // Only an independently observed current tree and matching reply may
    // advance a phase. A stale response has no effect at all.
    function reply(r) {
        if (!transaction || !r || r.epoch !== transaction.epoch
                || r.requestId !== transaction.requestId
                || r.sequence !== pendingSerial || r.operation !== pendingOperation
                || pendingOperation === "")
            return false;
        deadline.stop();
        const op = pendingOperation;
        pendingOperation = "";
        if (r.ok !== true || !sameContext(r.sample)) {
            if (op === "probe" && r.ok === false && r.unchanged === true
                    && r.legacyReturned === true && exactSlot(r.sample,false)) idle();
            else fail("unverified " + op);
            return false;
        }
        observation = clone(r.sample);
        if (op === "probe") {
            if (!exactSlot(observation,false)) { fail("legacy slot changed"); return false; }
            if (leaving) send("cancelLegacy","RESTORING");
            else send("releaseLegacy","RELEASING");
        } else if (op === "releaseLegacy") {
            if (!exactSlot(observation,false)) { fail("legacy release geometry"); return false; }
            if (leaving) send("cancelLegacy","RESTORING");
            else send("redockV2","REDOCKING");
        } else if (op === "redockV2") {
            if (!exactSlot(observation,true)) { fail("v2 redock geometry"); return false; }
            if (leaving) send("restoreLegacy","RESTORING");
            else send("admit","ADMITTING");
        } else if (op === "admit") {
            if (Policy.layout(sampleFor(observation,true,r.ack)).state !== "V2") {
                fail("invalid admission receipt"); return false;
            }
            if (leaving) send("revoke","REVOKING");
            else {
                receipt = clone(r.ack);
                machinePhase = "ACTIVE";
                presentationSample = sampleFor(observation,true,receipt);
                lease.restart();
            }
        } else if (op === "revoke") {
            if (!exactSlot(observation,true)) { fail("revocation geometry"); return false; }
            send("restoreLegacy","RESTORING");
        } else if (op === "heartbeat") {
            if (Policy.layout(sampleFor(observation,true,r.ack)).state !== "V2") {
                fail("invalid heartbeat receipt"); return false;
            }
            if (leaving) send("revoke","REVOKING");
            else {
                receipt = clone(r.ack);
                presentationSample = sampleFor(observation,true,receipt);
                lease.restart();
            }
        } else if (op === "restoreLegacy" || op === "cancelLegacy") {
            if (!exactSlot(observation,false) || r.legacyReturned !== true) {
                fail("legacy restoration not returned"); return false;
            }
            idle();
        } else {
            fail("unknown operation"); return false;
        }
        return true;
    }
    function requestHeartbeat() {
        if (machinePhase !== "ACTIVE" || leaving || pendingOperation !== "") return false;
        pendingOperation = "heartbeat";
        pendingSerial = ++serial;
        deadline.restart();
        operationRequested("heartbeat", {
            epoch:transaction.epoch, requestId:transaction.requestId,
            sequence:pendingSerial, hostId:transaction.hostId, guestId:transaction.guestId,
            rail:transaction.rail, inset:transaction.inset,
            host:clone(observation.host), guest:clone(observation.guest)
        });
        return true;
    }
    // A heartbeat must be produced by a NEW exact native status/tree/status
    // verification. A changed rectangle needs a matching fresh receipt.
    // Do not feed a cached receipt back as a heartbeat.
    function refresh(s, ack, sequence) {
        if (machinePhase !== "ACTIVE" || leaving || pendingOperation !== "") return false;
        if (!validId(sequence) || sequence <= serial) return false;
        if (!sameContext(s) || Policy.layout(sampleFor(s,true,ack)).state !== "V2") {
            fail("invalid heartbeat"); return false;
        }
        serial = sequence;
        observation = clone(s);
        receipt = clone(ack);
        presentationSample = sampleFor(observation,true,receipt);
        lease.restart();
        return true;
    }
    // No automatic recovery from an uncertain mutation. The future owner
    // must perform explicit reconciliation, then supply a new legacy proof.
    function recover(s, noOwnedPair) {
        if (machinePhase !== "HOLD" || noOwnedPair !== true || !sameContext(s)
                || !exactSlot(s,false)) return false;
        idle();
        return true;
    }
    Timer {
        id: deadline
        interval: Math.max(1, root.deadlineMs)
        repeat: false
        onTriggered: root.fail("operation timeout: " + root.pendingOperation)
    }
    Timer {
        id: lease
        interval: Math.max(1, root.receiptLeaseMs)
        repeat: false
        onTriggered: root.fail("receipt expired")
    }
}
