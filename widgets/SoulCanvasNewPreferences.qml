import QtQuick
import Quickshell
import Quickshell.Io
import "SoulCanvasNewPreferencePolicy.js" as Policy

// One SoulW-owned, bounded, local settings file. Only a successful New Canvas
// create publishes the captured form; Cancel and opening never write.
Scope{
    id:root
    required property var doc
    readonly property string preferencePath:Quickshell.dataDir+"/soul-new-canvas-v1.json"
    property var lastConfirmed:Policy.defaults()
    property bool loaded:false
    property bool writable:false
    property string status:""
    property string pending:""
    property string acknowledgedText:""
    readonly property bool saving:pending!==""
    function validGuide(value){return doc.validSkyGuide(value);}
    function confirm(value){
        const normalized=Policy.normalize(value,root.validGuide);
        if(!normalized)return false;
        lastConfirmed=normalized;
        if(!loaded||!writable||saving){status="LAST CANVAS SETTINGS // NOT SAVED";return false;}
        const encoded=Policy.encode(normalized,root.validGuide);
        if(acknowledgedText!==""&&encoded===acknowledgedText){status="LAST CANVAS SETTINGS SAVED";return true;}
        pending=encoded;
        file.setText(pending);
        return !saving&&status==="LAST CANVAS SETTINGS SAVED";
    }
    Component.onCompleted:file.text()
    FileView{
        id:file;path:root.preferencePath;preload:true;blockLoading:true;blockWrites:true;atomicWrites:true;printErrors:false;watchChanges:false
        onLoaded:{
            if(root.loaded)return;
            const record=Policy.decode(file.text(),root.validGuide);
            if(record){root.lastConfirmed=record;root.acknowledgedText=Policy.encode(record,root.validGuide);root.status="LAST CANVAS SETTINGS RESTORED";}
            else root.status="INVALID LAST CANVAS SETTINGS // DEFAULTS";
            root.writable=true;root.loaded=true;
        }
        onLoadFailed:function(error){
            if(root.loaded)return;
            root.writable=error===FileViewError.FileNotFound;root.loaded=true;
            root.status=root.writable?"":"LAST CANVAS SETTINGS // NOT READABLE";
        }
        onSaved:{if(root.saving){root.acknowledgedText=root.pending;root.pending="";root.status="LAST CANVAS SETTINGS SAVED";}}
        onSaveFailed:{if(root.saving){root.pending="";root.status="LAST CANVAS SETTINGS // NOT SAVED";}}
    }
}
