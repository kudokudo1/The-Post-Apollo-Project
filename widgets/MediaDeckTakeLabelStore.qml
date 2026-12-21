import QtQuick
import Quickshell
import Quickshell.Io
import "Px7TakeLabels.js" as Labels

// App-local display metadata only. No audio file is opened or renamed here.
Item {
    id: store
    visible: false
    property bool active: false
    required property var takes
    required property var identities
    readonly property bool ready: active && loaded && pending === null
    property bool loaded: false
    property var titles: ({})
    property var pending: null
    property string status: ""
    function label(ref, identity) {
        const key=Labels.exactKey(ref,identity,takes,identities);
        return key ? titles[key] ?? "" : "";
    }
    function save(ref, identity, text) {
        if (!ready) return false;
        const key=Labels.exactKey(ref,identity,takes,identities);
        const next=Labels.update(titles,key,text);
        if (!next) { status="LABEL NOT SAVED"; return false; }
        pending=next;
        status="";
        file.setText(JSON.stringify({version:1,labels:next})+"\n");
        return true;
    }
    onActiveChanged: if (!active && pending === null) { loaded=false; status=""; }
    FileView {
        id: file
        path: store.active || store.pending !== null ? Quickshell.dataDir + "/px7-take-labels-v1.json" : ""
        preload: store.active
        watchChanges: false
        atomicWrites: true
        printErrors: false
        onLoaded: {
            const labels=Labels.decode(text());
            if (labels === null) {
                store.loaded=false;
                store.status="LABEL FILE UNREADABLE";
            } else {
                store.titles=labels;
                store.loaded=true;
            }
        }
        onLoadFailed: error => {
            store.loaded=error === FileViewError.FileNotFound;
            if (store.loaded) store.titles=({});
            else store.status="LABEL FILE UNREADABLE";
        }
        onSaved: {
            if (store.pending === null) return;
            store.titles=store.pending;
            store.pending=null;
            store.status="LABEL SAVED";
        }
        onSaveFailed: {
            store.pending=null;
            store.status="LABEL NOT SAVED";
        }
    }
}
