import QtQuick
import Quickshell
import Quickshell.Io
import "SoulLayoutPreferencePolicy.js" as Policy

// One existing SoulW-owned local preference file. FileView performs actual
// atomic writes with save receipts. Layout is never stored in Canvas library.
Scope{
    id:root
    required property var draft
    readonly property string preferencePath:Quickshell.dataDir+"/soul-workspace-layout-v1.json"
    readonly property bool ready:loaded&&writable
    readonly property bool saving:pending!==null
    readonly property bool dirty:ready&&!!draft&&draft.layoutSnapshotText!==confirmedText
    readonly property string statusText:saving?"SAVING WORKSPACE LAYOUT":status.includes("NOT SAVED")||status.includes("NOT READABLE")?status:dirty?"WORKSPACE LAYOUT CHANGED":status!==""?status:"LOCAL WORKSPACE LAYOUT"
    property bool loaded:false
    property bool writable:false
    property bool restoring:false
    property var pending:null
    property string confirmedText:""
    property string status:""
    function flush(force=false){
        settle.stop();
        if(!ready||!draft||restoring||saving)return false;
        const text=draft.layoutSnapshotText;
        if(!text){status="INVALID WORKSPACE LAYOUT // NOT SAVED";return false;}
        if(!force&&text===confirmedText)return true;
        pending=text;
        // Tiny bounded typed payload, synchronous atomic FileView write:
        // explicit close/reset can complete before the owner is retired.
        file.setText(text);
        return pending===null&&confirmedText===text;
    }
    Connections{
        target:root.draft
        function onLayoutSnapshotTextChanged(){
            if(root.ready&&!root.restoring&&root.dirty)settle.restart();
        }
        function onLayoutResetRequested(){if(root.ready&&!root.restoring)root.flush(true);}
    }
    Timer{id:settle;interval:220;onTriggered:root.flush()}
    Component.onCompleted:file.text()
    Component.onDestruction:if(root.ready&&root.dirty)root.flush()
    FileView{
        id:file
        path:root.preferencePath
        preload:true
        blockLoading:true
        blockWrites:true
        atomicWrites:true
        printErrors:false
        watchChanges:false
        onLoaded:{
            if(root.loaded)return;
            const record=Policy.decode(file.text());
            root.restoring=true;
            if(record&&root.draft.applyLayout(record))root.status="WORKSPACE LAYOUT RESTORED";
            else{root.draft.reset();root.status="INVALID LAYOUT // DEFAULTS · EDIT OR RESET TO REPLACE";}
            root.confirmedText=root.draft.layoutSnapshotText;
            root.restoring=false;root.writable=true;root.loaded=true;
        }
        onLoadFailed:function(error){
            if(root.loaded)return;
            root.restoring=true;root.draft.reset();root.restoring=false;
            root.confirmedText=root.draft.layoutSnapshotText;
            root.writable=error===FileViewError.FileNotFound;
            root.status=root.writable?"LOCAL WORKSPACE LAYOUT // DEFAULTS":"WORKSPACE PREFERENCE NOT READABLE // DEFAULTS";
            root.loaded=true;
        }
        onSaved:{
            if(root.pending===null)return;
            root.confirmedText=root.pending;root.pending=null;root.status="WORKSPACE LAYOUT SAVED";
        }
        onSaveFailed:function(error){
            root.pending=null;root.status="WORKSPACE LAYOUT NOT SAVED";
        }
    }
}
