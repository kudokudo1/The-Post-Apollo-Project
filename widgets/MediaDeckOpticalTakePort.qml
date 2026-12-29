import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: port
    required property string peer
    property var media: null
    property var ticket: null
    property string state: "stop"
    property var meterObservation: null
    property int positionMs: -1
    property int durationMs: 0
    property string notice: ""
    property var deferred: null
    readonly property bool busy: command.running && command.action !== "status"
    signal seatResolved(var disc, bool accepted)
    signal ejectResolved(var disc, bool accepted)

    onPeerChanged: {
        meterObservation = null;
        const exact = media;
        const abandoned = deferred?.action === "eject";
        deferred = null;
        if (!media) return;
        ticket = null;
        media = null;
        if (abandoned) ejectResolved(exact,false);
        state = "stop";positionMs=-1;durationMs=0;
        notice = "OPTICAL OWNER CHANGED";
    }
    function invoke(action, disc = null, cueMs = null) {
        if (!peer) return false;
        if (command.running) {
            if (command.action !== "status" || deferred || !ticket
                    || !["play","pause","stop","rewind5","forward5","seek-cue","eject"].includes(action)) return false;
            deferred = action==="seek-cue" ? {action,peer,ticket,cueMs} : {action,peer,ticket};
            return true;
        }
        const file = disc?.shelfSource;
        const args = action === "seat" ? (disc?.writtenReceipt ? {action:"seat-written-cdr",receipt:disc.writtenReceipt,identity:disc.identity,uri:disc.ref} : file ? {action:"seat-shelf-audio", path:file.path,
            folder:file.folder, identity:file.identity} : {action, uri:disc?.ref, identity:disc?.identity})
            : action==="seek-cue" ? {action,ticket,positionMs:cueMs} : {action, ticket};
        if (action === "seat" ? !!media || !(args.uri || args.path) || !args.identity : !ticket) return false;
        command.action = action;
        command.peer = peer;
        command.requestTicket = action==="seat" ? "" : JSON.stringify(ticket);
        command.disc = action === "eject" ? media : disc;
        if (action !== "status") notice = "";
        command.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/optical_take_client.py"),
            peer,JSON.stringify(disc?.writtenReceipt && action==="seat" ? {action:"seat-written-cdr",receipt:disc.writtenReceipt} : args)]);
        return true;
    }
    function seekCue(expected,ms) {
        if(!expected||expected!==ticket||!canRun("rewind5")||!Number.isInteger(ms)||ms<0||ms>=durationMs)return false;
        return invoke("seek-cue",null,ms);
    }
    function canRun(action) {
        if (!media || !ticket || busy || !!deferred) return false;
        if (action === "play") return state !== "play";
        if (action === "pause") return state === "play";
        return ["stop","rewind5","forward5"].includes(action) && (state === "pause" || state === "play");
    }
    Timer {
        interval: 800; repeat: true
        running: !!port.ticket && !!port.peer
        onTriggered: port.invoke("status")
    }
    Process {
        id: command
        property string action
        property string peer
        property string requestTicket
        property var disc
        stdout: StdioCollector { id: receipt }
        onExited: code => {
            let row = null;
            try { row = JSON.parse(receipt.text); } catch (_) {}
            const current = peer === port.peer;
            const result = row?.result;
            const exactTicket=action==="seat" || command.requestTicket===JSON.stringify(port.ticket)
                && (action==="eject" ? result?.ticket===null : command.requestTicket===JSON.stringify(result?.ticket));
            const ok = code === 0 && row?.ok === true && current && exactTicket;
            if (action === "seat") {
                const exact = ok && result?.ticket?.[1] === (disc.shelfSource?.uri ?? disc.ref)
                    && result?.ticket?.[2] === disc.identity && result.state === "stop";
                if (exact) {
                    port.media = disc;
                    port.ticket = result.ticket;
                    port.state = result.state;
                    port.meterObservation = Object.freeze({ticket:port.ticket,state:port.state});
                } else port.notice = String(row?.error?.reason || row?.error?.message || "OPTICAL COULD NOT SEAT THIS TAKE");
                port.seatResolved(disc,exact);
            } else if (ok) {
                port.state = result.state;
                port.meterObservation = action === "eject" ? null : Object.freeze({ticket:port.ticket,state:port.state});
                const measured=Number.isInteger(result.positionMs)&&Number.isInteger(result.durationMs)
                    && result.positionMs>=0 && result.positionMs<=result.durationMs && result.durationMs>0;
                port.positionMs=measured?result.positionMs:-1;port.durationMs=measured?result.durationMs:0;
                if (action === "status" && port.deferred) {
                    const next = port.deferred;
                    port.deferred = null;
                    Qt.callLater(() => {
                        if (next.peer === port.peer && next.ticket === port.ticket)
                            port.invoke(next.action,null,next.cueMs);
                    });
                }
                if (action === "eject") {
                    port.media = null;
                    port.ticket = null;
                    port.notice = "EJECTED";
                    port.ejectResolved(disc,true);
                }
            } else {
                port.meterObservation = null;
                port.notice = String(row?.error?.reason || row?.error?.message || "OPTICAL TAKE IS UNAVAILABLE");
                if (action === "eject") port.ejectResolved(disc,false);
                if (action === "status") {
                    const exact = port.media;
                    const abandoned = port.deferred?.action === "eject";
                    port.deferred = null;
                    port.media = null;
                    if (abandoned) port.ejectResolved(exact,false);
                    port.ticket = null;
                    port.state = "stop";port.positionMs=-1;port.durationMs=0;
                }
            }
        }
    }
}
