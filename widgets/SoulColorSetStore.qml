import QtQuick
import Quickshell
import Quickshell.Io
import "SoulColorSetPolicy.js" as Policy
// Only explicit top Save writes; drafts and individual swatch additions are
// session-local until the owner receives FileView's atomic saved receipt.
Scope{
    id:root
    required property var draft
    readonly property string path:Quickshell.dataDir+"/soul-color-sets-v1.json"
    property bool loaded:false
    property var pending:null
    Connections{
        target:root.draft
        function onSaveRequested(candidate){
            if(!root.draft.ready||root.pending!==null){root.draft.refuseSave("COLOR SET STORE UNAVAILABLE");return;}
            const text=Policy.encode(candidate.record);
            if(!text){root.draft.refuseSave("INVALID COLOR SET");return;}
            root.pending=candidate;file.setText(text);
        }
    }
    Component.onCompleted:file.text()
    FileView{
        id:file;path:root.path
        preload:true;blockLoading:true;blockWrites:true;atomicWrites:true;printErrors:false;watchChanges:false
        onLoaded:{
            if(root.loaded)return;
            const value=Policy.decode(file.text());
            root.loaded=true;root.draft.ready=!!value&&root.draft.restore(value);
            root.draft.notice=root.draft.ready?"COLOR SETS RESTORED":"COLOR SET FILE INVALID // NOT OVERWRITTEN";
        }
        onLoadFailed:error=>{
            if(root.loaded)return;root.loaded=true;
            root.draft.ready=error===FileViewError.FileNotFound;
            root.draft.notice=root.draft.ready?"LOCAL COLOR SETS":"COLOR SET FILE NOT READABLE";
        }
        onSaved:{if(root.pending!==null){const saved=root.pending;root.pending=null;root.draft.acceptSaved(saved);}}
        onSaveFailed:error=>{root.pending=null;root.draft.refuseSave("COLOR SET NOT SAVED");}
    }
}
