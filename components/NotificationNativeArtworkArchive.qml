import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "../services/notifications/NotificationNativeIcon.js" as NativeIcon

// Capture only the already-visible native Image supplied by the exact live
// event. The importer receives our own private bounded PNG, never an app path.
Item {
    id: archive
    width:0;height:0;visible:false
    required property string eventKey
    required property int eventRevision
    property string attemptedKey:""
    property bool capturing:false
    function capture(artwork,ns,wide=false) {
        const id=eventKey,revision=eventRevision,runtime=Quickshell.env("XDG_RUNTIME_DIR");
        const key=JSON.stringify([id,revision,ns]);
        if(capturing||importer.running||attemptedKey===key||!artwork||!artwork.visible||artwork.status!==Image.Ready
            ||!NotificationsService.historyEnabled||!NotificationsService.liveExternalNotifications[id]
            ||!/^apollo-[0-9]{10,15}-[0-9]{1,12}$/.test(id)||!runtime.startsWith("/")
            ||String(artwork.source)!==String(Qt.resolvedUrl(ns))||!NativeIcon.allowedCapture(ns))return false;
        const index=NotificationsService.indexOfNotification(NotificationsService.notifications,id);
        if(index<0||NotificationsService.notifications.get(index).imagePreview)return false;
        attemptedKey=key;capturing=true;
        const token=id+"-"+Math.floor(Math.random()*0x100000000).toString(16).padStart(8,"0");
        const target=runtime+"/post-apollo-notification-"+token+".png";
        if(!artwork.grabToImage(result=>{
            capturing=false;
            if(!result||!result.saveToFile(target))return;
            importer.archiveId=id;importer.archiveRevision=revision;importer.archiveSource=ns;
            importer.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/notification_history_thumbnail.py"),token]);
        },wide?Qt.size(64,36):Qt.size(40, 40))){capturing=false;return false;}
        return true;
    }
    Process {
        id:importer
        property string archiveId:""
        property int archiveRevision:0
        property string archiveSource:""
        stdout:StdioCollector{id:thumbnailResult}
        onExited:code=>{if(code===0)NotificationsService.saveNativeImagePreview(archiveId,archiveSource,thumbnailResult.text.trim(),archiveRevision)}
    }
}
