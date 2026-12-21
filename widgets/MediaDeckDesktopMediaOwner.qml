import QtQuick
import QtQml.Models
import Quickshell
import "MediaDeckDesktopSavePolicy.js" as Saves

// Sole session coordinator for explicit Save + restoring committed records.
// The service verifies and writes exact metadata; the scene never does.
// Drop-to-receiver intentionally does not convert a parked row into a
// live source until a separate receiver/forget transaction is available.
Scope {
    id: owner
    required property var store
    property var displays: Quickshell.screens
    property var looseTakes: []
    property var looseTape: null
    property var rows: []
    readonly property var readyRows: rows.filter(row=>row.state==="ready")
    readonly property var displayRows: readyRows.filter(row=>!matchesLoose(row))
    property bool startupDone:false
    property int restoreTicket:0
    property var pending:null
    property int readbackRetries:0
    property string lastNotice:""
    readonly property string notice: lastNotice || (rows.some(row=>row.state==="source-changed")
        ? "SAVED CASSETTE SOURCE CHANGED / REISSUE AND SAVE" : "")

    function matchesLoose(row) {
        return row.receipt.kind==="take"
            ? looseTakes.some(disc=>disc.kind==="take" && disc.identity===row.receipt.identity && disc.ref===row.receipt.uri)
            : looseTape?.desktopFolderIdentity===row.receipt.identity && looseTape?.folder===row.receipt.folder;
    }
    function canSave(kind,source,exact) {
        if (!startupDone || restoreTicket || pending || !source || !exact) return false;
        const offer=Saves.offer(kind,exact,kind==="take" ? source.parkedRect : source.pose,source.parkedOutput);
        return !!offer && !readyRows.some(row=>row.receipt.kind===offer.receipt.kind
            && row.receipt.identity===offer.receipt.identity && row.receipt.uri===offer.receipt.uri
            && row.receipt.folder===offer.receipt.folder);
    }
    function request(kind,source,exact) {
        if (!canSave(kind,source,exact) || !source?.desktopSaveIdle
                || (kind==="take" ? source.disc : source.token)!==exact) return false;
        const pose=kind==="take" ? source.parkedRect : source.pose;
        const offer=Saves.offer(kind,exact,pose,source.parkedOutput);
        if (!offer) return false;
        const ticket=kind==="take"
            ? store.saveTake(offer.receipt.uri,offer.receipt.identity,offer.pose,offer.size)
            : store.saveCassette(offer.receipt.folder,offer.receipt.identity,offer.pose,offer.size);
        if (!ticket) return false;
        source.desktopSaveHeld=true;
        lastNotice="";
        pending=Object.freeze({ticket,kind,source,exact,offer,savedId:"",reconcile:false});
        return true;
    }
    function finishPending(retire) {
        const p=pending;
        pending=null;
        if (!p?.source) return;
        if (!retire) lastNotice="MEDIA NOT CONFIRMED SAVED / ORIGINAL KEPT";
        if (retire && (p.kind==="take" ? p.source.disc : p.source.token) === p.exact) {
            if (p.kind==="take") p.source.retireExact(p.exact);
            else p.source.retire(p.exact);
        }
        if (p.source) p.source.desktopSaveHeld=false;
    }
    function restore() {
        if (restoreTicket) return;
        if (!displays.length) {
            if (pending) finishPending(false);
            return;
        }
        restoreTicket=store.loadSaved(displays);
        if (!restoreTicket && ++readbackRetries < 8) startRestore.restart();
        else if (!restoreTicket && pending) finishPending(false);
    }

    // Wait for the initial display inventory to settle. A hotplug after the
    // first restore never silently moves parked records to another screen.
    Timer {
        id:startRestore
        interval: owner.pending ? 125 : 700
        onTriggered: owner.restore()
    }
    Component.onCompleted: if (displays.length) startRestore.start()
    onDisplaysChanged: {
        if (!startupDone && !restoreTicket && displays.length) {
            readbackRetries=0;
            startRestore.restart();
        }
    }
    Connections {
        target:owner.store
        function onFinished(ticket,operation,result) {
            const p=owner.pending;
            if (operation==="save" && p && ticket===p.ticket) {
                const saved=result?.state==="saved" && typeof result.id==="string" && !!result.id;
                if (!saved && result?.state!=="outcome-unknown") {owner.finishPending(false);return;}
                owner.pending=Object.freeze(Object.assign({},p,{savedId:saved?result.id:"",reconcile:true}));
                owner.readbackRetries=0;
                startRestore.restart();
            } else if (operation==="restore" && ticket===owner.restoreTicket) {
                owner.restoreTicket=0;
                if (result?.state!=="restored" || !Array.isArray(result.items)) {
                    if (owner.pending) owner.finishPending(false);
                    return;
                }
                if (p?.reconcile) {
                    const matches=result.items.filter(row=>row.state==="ready"
                        && (!p.savedId || row.id===p.savedId) && Saves.equalSavedRecord(row,p.offer));
                    if (matches.length===1) owner.finishPending(true);
                    else owner.finishPending(false);
                }
                owner.rows=result.items;
                owner.startupDone=true;
            }
        }
    }
    Instantiator {
        model:owner.displays
        delegate:MediaDeckDesktopMediaScene {
            required property var modelData
            output:modelData
            records:owner.displayRows
        }
    }
}
