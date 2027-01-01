import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
ShellRoot {
    Timer {
        interval:50;repeat:true;running:true
        onTriggered: {
            const items=SystemTray.items.values;
            if(items.length!==2)return;
            const address=items.map(v=>v.registrationAddress);
            const distinct=address[0]!==address[1]&&items[0].registrationService!==items[1].registrationService;
            const exact=items.every(v=>v.id==="chrome_status_icon_1"&&
                v.registrationService.startsWith(":")&&v.registrationAddress===v.registrationService+v.registrationObjectPath);
            const paths=items.map(v=>v.registrationObjectPath).sort();
            if(!distinct||!exact||paths.join(",")!=="/Other,/StatusNotifierItem"){
                console.error("TRAY_REGISTRATION_NATIVE_FAIL");Qt.exit(1);return;
            }
            console.log("TRAY_REGISTRATION_NATIVE_PASS");
            Qt.quit();
        }
    }
}
