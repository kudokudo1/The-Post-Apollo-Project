import QtQuick
import QtQml.Models
import Quickshell
import "MediaDeckDesktopSavePolicy.js" as Saves
import "MediaDeckPortableMediaPolicy.js" as PortableWork
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
import "MediaDeckDesktopMediaGeometry.js" as Geometry
import "MediaDeckExactObjectLedger.js" as ExactObjects

// Sole session coordinator for explicit Save + restoring committed records.
// The service verifies and writes exact metadata; the scene never does.
// A desktop move updates only its metadata. A deliberate drop over the
// deck hands the exact receipt back to the normal loose-media layer.
Scope {
    id: owner
    required property var store
    property var displays: Quickshell.screens
    property var workOnOutput:null
    function rejectWork(row) {
        for (let i=0; i<scenes.count; ++i) scenes.objectAt(i)?.rejectWork(row);
    }
    function sceneForOutput(output) {
        if (!output) return null;
        for (let i=0;i<scenes.count;++i) {
            const scene=scenes.objectAt(i);
            if (scene && PortableWork.sameOutput(scene.output,output)) return scene;
        }
        return null;
    }
    function reorder(output) { sceneForOutput(output)?.requestUpperOrder(); }
    property var looseTakes: []
    property var looseTape: null
    property var looseSources: []
    property var opticalCueSlotsFor:null
    function discKind(kind) {return kind==="take" || kind==="optical-written" || kind==="photo";}
    function exactOffer(kind,source,media) {
        const cues=kind==="optical-written" && typeof opticalCueSlotsFor==="function" ? opticalCueSlotsFor(media) : null;
        return Saves.offer(kind,media,discKind(kind) ? source.parkedRect : source.pose,source.parkedOutput,cues,kind==="photo"?(source.looseFaceAngle??0):0);
    }
    function saveReceipt(receipt,pose,size,id=null) {
        if(receipt.kind==="optical-written")return store.saveOpticalWritten(receipt,pose,size,id);
        if(receipt.kind==="photo")return store.savePhoto(receipt,pose,size,id);
        if(receipt.kind==="take")return store.saveTake(receipt.uri,receipt.identity,pose,size,id);
        return store.saveCassette(receipt.folder,receipt.identity,pose,size,id);
    }
    // The previous durable placement belongs to the *same* resumed immutable
    // media object, not a matching filename or a newly issued copy. The
    // bounded session ledger retires exact saved keys and caps inactive receipts.
    property var durableMedia: ExactObjects.create(128)
    property bool autoScanQueued:false
    onLooseSourcesChanged: scheduleAutoPark()
    onStartupDoneChanged: if (startupDone) {scheduleAutoPark();schedulePhotoPreview();}
    onRestoreTicketChanged: if (!restoreTicket) scheduleAutoPark()
    onPendingChanged: if (!pending) scheduleAutoPark()
    onDropChanged: if (!drop) scheduleAutoPark()
    property var rows: []
    property var photoTicket:null
    property var photoAttempts:({})
    Timer{id:photoScanDelay;interval:0;onTriggered:owner.scanPhotoPreview()}
    function photoReady(row,proof){
        const r=row?.receipt;
        return r?.kind==="photo"&&proof?.kind==="shelf-file"&&r.path===proof.path&&r.folder===proof.folder
            &&r.name===proof.name&&r.identity===proof.identity&&Photo.valid(proof.photo,r.name);
    }
    function preservePhotoRows(incoming,held=null){
        return incoming.map(row=>{
            if(row.state!=="ready"||row.receipt?.kind!=="photo")return row;
            const prior=rows.find(v=>v.state==="ready"&&v.id===row.id&&Saves.sameSource(v.receipt,row.receipt));
            const proof=photoReady(row,held)?held:photoReady(row,prior?.photo)?prior.photo:null;
            return proof?Object.assign({},row,{photo:proof}):row;
        });
    }
    function schedulePhotoPreview(){
        if(!photoScanDelay.running)photoScanDelay.start();
    }
    function scanPhotoPreview(){
        if(!startupDone||restoreTicket||pending||drop||photoTicket||store.busy)return;
        const row=readyRows.find(v=>v.receipt?.kind==="photo"&&!photoReady(v,v.photo)&&!photoAttempts[v.id]&&typeof store.photoPreview==="function");
        if(!row)return;
        const ticket=store.photoPreview(row);if(!ticket)return;
        photoAttempts=Object.assign({},photoAttempts,{[row.id]:true});photoTicket={ticket,row};
    }
    onRowsChanged:schedulePhotoPreview()
    onPhotoTicketChanged:if(!photoTicket)schedulePhotoPreview()
    readonly property var readyRows: rows.filter(row=>row.state==="ready")
    readonly property var displayRows: readyRows.filter(row=>!matchesLoose(row))
    property bool startupDone:false
    property int restoreTicket:0
    property var pending:null
    property var drop:null
    property var prepareResume: null // reserves one invisible portable disc before an exact forget
    property int readbackRetries:0
    property string lastNotice:""
    readonly property string notice: lastNotice || (rows.some(row=>row.state==="source-changed")
        ? "SAVED CASSETTE SOURCE CHANGED / REISSUE AND SAVE" : "")

    function matchesLoose(row) {
        if(row.receipt.kind==="photo")return looseTakes.some(disc=>disc.kind==="shelf-file"&&disc.identity===row.receipt.identity&&disc.shelfFile?.path===row.receipt.path);
        return discKind(row.receipt.kind)
            ? looseTakes.some(disc=>disc.kind===(row.receipt.kind==="optical-written" ? "px9-data-cdr-written" : "take")
                && disc.identity===row.receipt.identity && disc.ref===row.receipt.uri)
            : looseTape?.desktopFolderIdentity===row.receipt.identity && looseTape?.folder===row.receipt.folder;
    }
    function looseMedia(source) { return source?.disc ?? source?.token ?? null; }
    function scheduleAutoPark() {
        if (autoScanQueued) return;
        autoScanQueued=true;
        Qt.callLater(function() { owner.autoScanQueued=false; owner.scanAutoPark(); });
    }
    function changedWork(source) {
        const exact=looseMedia(source), marker=exact ? durableMedia.get(exact) : null;
        if (marker && source.workingMode===true) marker.attempted=false;
        scheduleAutoPark();
    }
    function sameSourceOffer(offer,row) {
        return !!offer && !!row && offer.size===row.size && Saves.sameSource(offer.receipt,row.receipt);
    }
    function scanAutoPark() {
        if (!startupDone || restoreTicket || pending || drop || store.busy) return;
        for (const source of looseSources) {
            const exact=looseMedia(source), marker=exact ? durableMedia.get(exact) : null;
            if (!marker) continue;
            if (source.workingMode===true) { marker.attempted=false; continue; }
            // Wait for the real implicit grab, transfer, ejection animation
            // or saved-source lock to release. A seated item isn't a loose
            // source at all and is never forced out for this policy.
            if (source.workingMode!==false || marker.attempted || !source.parkedOutput
                    || source.portableGrabActive || source.desktopSaveHeld || !source.desktopSaveIdle) continue;
            const kind=marker.row.receipt.kind;
            const offer=exactOffer(kind,source,exact);
            marker.attempted=true; // one attempt per final close, no failure loop
            if (!sameSourceOffer(offer,marker.row) || !request(kind,source,exact,true)) {
                lastNotice="AUTO SAVE NOT STARTED / MEDIA KEPT AT DESKTOP LEVEL";
                continue;
            }
            return; // the one existing writer settles before the next scan
        }
    }
    function canSave(kind,source,exact) {
        if (!startupDone || restoreTicket || pending || drop || !source || !exact) return false;
        const offer=exactOffer(kind,source,exact);
        return !!offer && !readyRows.some(row=>Saves.sameSource(row.receipt,offer.receipt));
    }
    function request(kind,source,exact,automatic=false) {
        if (!canSave(kind,source,exact) || !source?.desktopSaveIdle
                || (discKind(kind) ? source.disc : source.token)!==exact) return false;
        const offer=exactOffer(kind,source,exact);
        if (!offer) return false;
        const ticket=saveReceipt(offer.receipt,offer.pose,offer.size);
        if (!ticket) return false;
        source.desktopSaveHeld=true;
        lastNotice="";
        pending=Object.freeze({ticket,kind,source,exact,offer,automatic,savedId:"",reconcile:false});
        return true;
    }
    function finishPending(retire) {
        const p=pending;
        pending=null;
        if (!p?.source) return;
        if (!retire) lastNotice=p.automatic ? "AUTO SAVE NOT CONFIRMED / MEDIA KEPT AT DESKTOP LEVEL"
            : "MEDIA NOT CONFIRMED SAVED / ORIGINAL KEPT";
        else durableMedia.delete(p.exact);
        if (retire && (discKind(p.kind) ? p.source.disc : p.source.token) === p.exact) {
            if (discKind(p.kind)) p.source.retireExact(p.exact);
            else p.source.retire(p.exact);
        }
        if (p.source) p.source.desktopSaveHeld=false;
        scheduleAutoPark();
    }
    function handleDrop(row, output, pointer, fullPose, desktopPose, workDrop=true) {
        if (!startupDone || restoreTicket || pending || drop || !output || !row
                || !displayRows.some(current=>current.id===row.id && Saves.equalSavedRecord(current,row))
                || row.pose.output!==output.name || row.pose.screenWidth!==output.width
                || row.pose.screenHeight!==output.height) return false;
        const take=discKind(row.receipt.kind);
        const clamp=(n,max)=>Math.max(0,Math.min(max,n));
        const photo=row.receipt.kind==="photo"?Geometry.clampPhoto(row,desktopPose,output.width,output.height):null;
        if(row.receipt.kind==="photo"&&!photo)return false;
        const x=photo?.x??clamp(desktopPose.x,output.width-(take ? row.size : 225.5*row.size));
        const y=photo?.y??clamp(desktopPose.y,output.height-(take ? row.size : 132.5*row.size));
        const pose=Object.freeze(Object.assign({},row.pose,{x,y}));
        const plan=workDrop && prepareResume ? prepareResume(row,output,pointer,fullPose) : null;
        if (plan?.blocked) {
            lastNotice=plan.notice || "MEDIA NOT RESUMED / DESKTOP PLACEMENT KEPT";
            return false;
        }
        if (!plan && x===row.pose.x && y===row.pose.y) return false;
        const ticket=plan ? (["optical-written","photo"].includes(row.receipt.kind) ? store.forgetPlacement(row,row.receipt.kind)
            : take ? store.forgetTake(row) : store.forgetCassette(row))
            : saveReceipt(row.receipt,pose,row.size,row.id);
        if (!ticket) {
            plan?.finish(false);
            if (plan) lastNotice="MEDIA RESUME NOT STARTED / SAVED PLACEMENT KEPT";
            return false;
        }
        lastNotice="";
        drop={ticket,row,pose,plan,reconcile:false};
        return true;
    }
    function finishDrop(confirmed) {
        const transaction=drop;
        drop=null;
        if (confirmed && transaction?.plan?.media)
            durableMedia.set(transaction.plan.media,{row:transaction.row,attempted:false});
        transaction?.plan?.finish(confirmed);
        scheduleAutoPark();
        if (!confirmed) {
            lastNotice=transaction?.plan ? "MEDIA RESUME NOT CONFIRMED / SAVED PLACEMENT KEPT" : "DESKTOP MOVE NOT CONFIRMED";
            if (transaction?.plan) rejectWork(transaction.row);
        }
    }
    function restore() {
        if (restoreTicket) return;
        // A forget readback can still establish exact ID absence after disconnect.
        if (!displays.length && !drop) {
            if (pending) finishPending(false);
            return;
        }
        restoreTicket=store.loadSaved(displays);
        if (!restoreTicket && ++readbackRetries < 8) startRestore.restart();
        else if (!restoreTicket) {
            if (pending) finishPending(false);
            if (drop) finishDrop(false);
        }
    }

    // Wait for the initial display inventory to settle. A hotplug after the
    // first restore never silently moves parked records to another screen.
    Timer {
        id:startRestore
        interval: owner.pending || owner.drop ? 125 : 700
        onTriggered: owner.restore()
    }
    Component.onCompleted: if (displays.length) startRestore.start()
    onDisplaysChanged: {
        if (!startupDone && !restoreTicket && displays.length) {
            readbackRetries=0;
            startRestore.restart();
        }
    }
    Instantiator {
        model:owner.looseSources
        delegate:Connections {
            required property var modelData
            target:modelData
            ignoreUnknownSignals:true
            function onWorkingModeChanged() { owner.changedWork(target); }
            function onDesktopSaveIdleChanged() { owner.scheduleAutoPark(); }
            function onDesktopSaveHeldChanged() { owner.scheduleAutoPark(); }
            function onPortableGrabActiveChanged() { owner.scheduleAutoPark(); }
            function onDiscChanged() { owner.scheduleAutoPark(); }
            function onTokenChanged() { owner.scheduleAutoPark(); }
            function onParkedOutputChanged() { owner.scheduleAutoPark(); }
        }
    }
    Connections {
        target:owner.store
        function onBusyChanged() { if (!owner.store.busy) {owner.scheduleAutoPark();owner.schedulePhotoPreview();} }
        function onFinished(ticket,operation,result) {
            if(operation==="photo-preview"&&owner.photoTicket?.ticket===ticket){
                const q=owner.photoTicket;owner.photoTicket=null;
                const row=owner.rows.find(v=>v.id===q.row.id&&v.state==="ready"&&Saves.equalSavedRecord(v,q.row));
                if(row&&result?.state==="photo-ready"&&result.id===row.id&&owner.photoReady(row,result.media))
                    owner.rows=owner.rows.map(v=>v===row?Object.assign({},v,{photo:result.media}):v);
                return;
            }
            const p=owner.pending;
            const d=owner.drop;
            if (d && !d.reconcile && ticket===d.ticket
                    && operation===(d.plan ? "forget" : "save")) {
                const expected=d.plan ? "forgotten" : "saved";
                if (result?.state===expected && result.id===d.row.id) {
                    owner.rows=d.plan ? owner.rows.filter(row=>row.id!==d.row.id)
                        : owner.rows.map(row=>row.id===d.row.id ? Object.assign({},row,{pose:d.pose}) : row);
                    owner.finishDrop(true);
                } else if (result?.state==="outcome-unknown") {
                    owner.drop=Object.assign({},d,{reconcile:true});
                    owner.readbackRetries=0;
                    startRestore.restart();
                } else owner.finishDrop(false);
            } else if (operation==="save" && p && ticket===p.ticket) {
                const saved=result?.state==="saved" && typeof result.id==="string" && !!result.id;
                if (!saved && result?.state!=="outcome-unknown") {owner.finishPending(false);return;}
                owner.pending=Object.freeze(Object.assign({},p,{savedId:saved?result.id:"",reconcile:true}));
                owner.readbackRetries=0;
                startRestore.restart();
            } else if (operation==="restore" && ticket===owner.restoreTicket) {
                owner.restoreTicket=0;
                if (result?.state!=="restored" || !Array.isArray(result.items)) {
                    if (d?.reconcile && ++owner.readbackRetries < 8) startRestore.restart();
                    else if (d) owner.finishDrop(false);
                    if (owner.pending) owner.finishPending(false);
                    return;
                }
                if (d?.reconcile) {
                    const restored=result.items.find(row=>row.id===d.row.id);
                    owner.rows=owner.preservePhotoRows(result.items,p?.kind==="photo"?p.exact?.shelfFile:null);
                    owner.finishDrop(d.plan ? !restored
                        : restored?.state==="ready" && Saves.equalSavedRecord(restored,
                            Object.assign({},d.row,{pose:d.pose})));
                }
                if (p?.reconcile) {
                    const matches=result.items.filter(row=>row.state==="ready"
                        && (!p.savedId || row.id===p.savedId) && Saves.equalSavedRecord(row,p.offer));
                    if (matches.length===1) owner.finishPending(true);
                    else owner.finishPending(false);
                }
                owner.rows=owner.preservePhotoRows(result.items,p?.kind==="photo"?p.exact?.shelfFile:null);
                owner.startupDone=true;owner.schedulePhotoPreview();
            }
        }
    }
    Instantiator {
        id: scenes
        objectName:"mediaDeckDesktopScenes"
        model:owner.displays
        delegate:MediaDeckDesktopMediaScene {
            required property var modelData
            output:modelData
            records:owner.displayRows
            workingMode:typeof owner.workOnOutput==="function" && owner.workOnOutput(output)===true
            ownerBusy:!!owner.drop || !!owner.pending || !!owner.restoreTicket
            dropRequested:(row,pointer,fullPose,desktopPose,workDrop)=>
                owner.handleDrop(row,output,pointer,fullPose,desktopPose,workDrop)
        }
    }
}
