import QtQuick
import Quickshell
import Quickshell.Io

// One scoped grant for recognized physical access paths. A failed or
// expired process remains visibly unready; this is not a host network switch.
Scope {
    id: lease
    property bool intent: false
    property bool acknowledged: false
    property bool stopping: false
    readonly property bool ready: intent && holder.running && acknowledged

    function update() {
        if (!intent) {
            acknowledged=false;
            if (holder.running) { stopping=true; holder.running=false; }
        } else if (!holder.running) {
            acknowledged=false;
            holder.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_internet_lease.py"),"hold"]);
        }
    }
    onIntentChanged: update()
    Component.onCompleted: update()
    Process {
        id:holder
        stdinEnabled:true
        stdout:SplitParser {
            onRead: line => { if (lease.intent && line==="HIFI INTERNET READY") lease.acknowledged=true; }
        }
        onExited: {
            const continueAfterClose=lease.stopping && lease.intent;
            lease.stopping=false;
            lease.acknowledged=false;
            if (continueAfterClose) Qt.callLater(lease.update);
        }
    }
}
