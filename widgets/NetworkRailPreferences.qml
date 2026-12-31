import QtQuick
import Quickshell
import Quickshell.Io
import "NetworkRailPolicy.js" as Policy

// The single Network window owns these local organization preferences.
// No automatic initialization write; invalid or newer files are not overwritten.
Item {
    id:root
    property string storagePath:Quickshell.dataDir+"/network-rail-v1.json"
    property string state:"loading"
    property string notice:""
    property var document:Policy.defaults()
    property var pending:null
    readonly property bool writable:state==="ready"||state==="empty"
    function edit(op,id,value,extra){
        if(!writable)return false;
        const next=Policy.edit(document,op,id,value,extra);
        if(!next){notice="INVALID OR UNCHANGED FOLDER EDIT";return false;}
        pending=next;state="saving";notice="SAVING FOLDER LAYOUT…";file.setText(JSON.stringify(next,null,2)+"\n");return true;
    }
    function apply(raw){if(state==="saving")return;const d=Policy.parse(raw);if(d){document=d;state="ready";notice="";}else{state="error";notice="FOLDER SETTINGS INVALID // DEFAULT VIEW, NO OVERWRITE";}}
    FileView{id:file;path:root.storagePath;watchChanges:false;atomicWrites:true;blockWrites:false;printErrors:false
        onLoaded:root.apply(file.text())
        onLoadFailed:error=>{if(root.state==="saving")return;if(error===FileViewError.FileNotFound){root.state="empty";root.document=Policy.defaults();root.notice="";}else{root.state="error";root.notice="FOLDER SETTINGS UNAVAILABLE";}}
        onSaved:{if(root.state!=="saving"||!root.pending)return;root.document=root.pending;root.pending=null;root.state="ready";root.notice="FOLDER LAYOUT SAVED";}
        onSaveFailed:error=>{root.pending=null;root.state="error";root.notice="FOLDER LAYOUT SAVE FAILED // NOT CHANGED";}
    }
}
