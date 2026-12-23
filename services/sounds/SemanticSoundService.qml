pragma Singleton
import QtQuick
import Quickshell
import "SemanticSoundPolicy.js" as Policy

// Shared shell interface sound. Separate from Music, voice and Clock alarms.
// No persistent profile writes, process launches, network or audio routing.
Scope {
    id: service
    property var profile: Policy.normalize(Policy.defaultProfile())
    readonly property bool backendPresent: backendLoader.item !== null
    readonly property bool busy: pending !== null
    readonly property string category: Policy.category
    property var pending: null
    property double sequence: 0
    property string dispatched: ""
    property string lastOutcome: "NOT REQUESTED"
    property string lastAdmission: "NOT REQUESTED"
    onProfileChanged: {
        if (pending) finish(pending.id,"CANCELLED");
        unloadWhenIdle(false);
    }
    // Receipts describe the local Qt backend, never an audible result or the
    // success of a separate instrument operation.
    signal receipt(string id, string event, string state)
    function replaceProfile(draft) {
        const next=Policy.normalize(draft);
        if (!next) return false;
        if (pending) finish(pending.id,"CANCELLED");
        profile=next;
        unloadWhenIdle();
        return true;
    }
    function request(event) { return admit(event,false); }
    // Call only from an explicit preview action; disabled preference stays off.
    function preview(event) { return admit(event,true); }
    function admit(event,preview) {
        const verdict=Policy.admit(profile,event,preview,busy,cooldown.running);
        if (!verdict.ok) { lastAdmission=verdict.reason; return ""; }
        if (sequence>=Number.MAX_SAFE_INTEGER) { lastAdmission="SEQUENCE_EXHAUSTED"; return ""; }
        const id=String(++sequence);
        pending=Object.freeze({id:id,event:verdict.event,asset:verdict.asset,gain:verdict.gain});
        dispatched="";
        lastAdmission="ACCEPTED";
        lastOutcome="REQUESTED";
        cooldown.interval=verdict.cooldown;
        cooldown.restart();
        // Return the accepted ID before a synchronous backend can settle it.
        Qt.callLater(function() {
            if (service.pending?.id!==id) return;
            deadline.interval=1000;
            deadline.restart();
            if (!backendLoader.active) backendLoader.active=true;
            else service.dispatch();
        });
        return id;
    }
    function dispatch() {
        const current=pending, item=backendLoader.item;
        if (!current || !item || dispatched===current.id) return;
        dispatched=current.id;
        if (!item.begin(current.id,current.asset,current.gain))
            finish(current.id,"BACKEND_UNAVAILABLE");
    }
    function finish(id,state) {
        const current=pending;
        if (!current || current.id!==id) return;
        pending=null;
        dispatched="";
        deadline.stop();
        backendLoader.item?.cancel(id);
        lastOutcome=state;
        receipt(id,current.event,state);
        unloadWhenIdle(state==="BACKEND_UNAVAILABLE" || state==="BACKEND_TIMEOUT");
    }
    function unloadWhenIdle(force=false) {
        Qt.callLater(function() {
            if (service.pending) return;
            const p=Policy.normalize(service.profile);
            if (force || !p || !p.enabled || p.muted || p.gain===0
                || p.categories[Policy.category].muted || p.categories[Policy.category].gain===0)
                backendLoader.active=false;
        });
    }
    Timer { id: cooldown; repeat:false }
    Timer {
        id: deadline; repeat:false
        onTriggered: if (service.pending) service.finish(service.pending.id,"BACKEND_TIMEOUT")
    }
    Loader {
        id: backendLoader
        active: false
        asynchronous: true
        source: "SemanticSoundBackend.qml"
        onLoaded: service.dispatch()
        onStatusChanged: if (status===Loader.Error && service.pending)
            service.finish(service.pending.id,"BACKEND_UNAVAILABLE")
    }
    Connections {
        target: backendLoader.item
        function onStarted(id) {
            if (service.pending?.id!==id) return;
            service.lastOutcome="BACKEND_STARTED";
            service.receipt(id,service.pending.event,"BACKEND_STARTED");
            if (service.pending?.id===id) { deadline.interval=400; deadline.restart(); }
        }
        function onEnded(id) { service.finish(id,"BACKEND_ENDED"); }
        function onFailed(id,reason) { service.finish(id,reason); }
    }
}
