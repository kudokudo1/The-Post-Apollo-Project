import QtQuick
import "NoteAttachmentReadPolicy.js" as Policy

// Owned by the visible READ loader. No polling, no writes, no retry.
Item {
    id: session
    property var store: null
    property bool enabledForRead: false
    property var segments: null
    property var receipts: ({})
    property var planned: []
    property string pendingRef: ""
    property bool retired: false
    property bool initialized: false
    property int epoch: 0
    function reset() {
        epoch++;
        receipts=({});
        planned=[];
        // A submitted operation must drain before another starts.
        if (!enabledForRead) return;
        planned=Policy.references(segments);
        const current=epoch;
        Qt.callLater(function(){if(current===epoch) pump();});
    }
    property int pendingEpoch: -1
    function pump() {
        if (retired || !enabledForRead || !store || pendingRef!=="" || store.attachmentBusy || !planned.length) return;
        const ref=planned[0];
        planned=planned.slice(1);
        pendingRef=ref;pendingEpoch=epoch;
        if (!store.requestAttachmentRead(ref)) {
            pendingRef="";pendingEpoch=-1;
            // Stop on rejected submission; no automatic retries.
            planned=[];
        }
    }
    function finish(ref,receipt,error) {
        if (ref!==pendingRef || pendingRef==="") return;
        const accepted=pendingEpoch===epoch && enabledForRead && !retired;
        pendingRef="";pendingEpoch=-1;
        if (accepted && !error && Policy.receiptMatches(ref,receipt))
            receipts=Object.assign({},receipts,{[ref]:receipt});
        const current=epoch;
        Qt.callLater(function(){if(current===epoch) pump();});
    }
    // Checklist toggles do not change the set of image references.
    readonly property string referenceKey: JSON.stringify(Policy.references(segments).sort())
    onReferenceKeyChanged: if(initialized) reset()
    onEnabledForReadChanged: if(initialized) reset()
    onStoreChanged: if(initialized) {retired=true;receipts=({});planned=[];}
    Component.onCompleted: {initialized=true;reset();}
    Component.onDestruction: {retired=true;receipts=({});planned=[];}
    Connections {
        target: session.store
        ignoreUnknownSignals: true
        function onAttachmentResolved(ref,receipt,error) {session.finish(ref,receipt,error);}
        function onAttachmentBusyChanged() {
            if (session.store && !session.store.attachmentBusy) Qt.callLater(function(){session.pump();});
        }
    }
}
