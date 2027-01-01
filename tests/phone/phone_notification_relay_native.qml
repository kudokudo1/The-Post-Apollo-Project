import QtQuick
import Quickshell
import Quickshell.Services.Notifications
ShellRoot {
    NotificationServer {
        keepOnReload:false
        onNotification:function(n) {
            n.tracked=true
            const label=n.summary
            Qt.callLater(()=>{
                const accepted=n.beginPhoneBindingReview();
                if((label==="spoof" && accepted) || (label!=="spoof" && !accepted)) {
                    console.error("PHONE_RELAY_NATIVE_FAIL");Qt.exit(1);return;
                }
                console.log("PHONE_RELAY_ATTEMPT",label,accepted);
            })
        }
    }
}
