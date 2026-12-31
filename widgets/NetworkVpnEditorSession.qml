import QtQuick
import Quickshell
import Quickshell.Io

// The actual provider editor owns sensitive fields; the Network QML layer
// holds only selected mode, exact nonsecret receipt and fixed outcome status.
Item {
    id: root
    objectName: "networkVpnEditorSession"
    property bool awaiting: false
    readonly property bool busy: awaiting || editor.running
    property bool hold: false
    property string mode: ""
    property var receipt: null
    property string status: ""
    property bool exited: false
    property bool received: false
    property bool exitOk: false
    property string code: ""
    signal saved(string mode)
    function begin(selected,exact) {
        if (busy || hold || typeof selected!=="string" || !selected.startsWith("vpn-")) return false
        mode=selected;receipt=exact;status="OPENING INSTALLED VPN EDITOR"
        awaiting=true;exited=false;received=false;exitOk=false;code=""
        editor.running=true
        return true
    }
    function settle() {
        if (!awaiting || !exited || !received) return
        const statuses={
            CANCELLED:"VPN EDIT CANCELLED",
            SAVED_INACTIVE:"VPN SAVED // INACTIVE",
            SAVED_EXISTING:"VPN CONFIGURATION SAVED // NEXT CONNECTION",
            EDITOR_UNAVAILABLE:"INSTALLED VPN EDITOR UNAVAILABLE",
            STALE_PROFILE:"PROFILE CHANGED OR ACTIVE // REFRESH",
            MODE_CHANGED:"PROVIDER OR PROTOCOL CHANGED // REFUSED",
            INVALID_CONFIGURATION:"VPN CONFIGURATION REFUSED",
            OUTCOME_UNKNOWN:"OUTCOME UNKNOWN // CHECK SAVED PROFILES"
        }
        const result=exitOk && Object.prototype.hasOwnProperty.call(statuses,code)?code:"OUTCOME_UNKNOWN"
        status=statuses[result]
        hold=result==="OUTCOME_UNKNOWN"
        receipt=null;awaiting=false
        if(result==="SAVED_INACTIVE"||result==="SAVED_EXISTING")saved(mode)
    }
    Process {
        id: editor
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/vpn_editor.py"),root.mode,JSON.stringify(root.receipt)]
        stdout:StdioCollector {
            onStreamFinished:{
                try{root.code=String(JSON.parse(text).code??"")}catch(_){root.code=""}
                root.received=true;root.settle()
            }
        }
        onExited:(code,signal)=>{
            root.exitOk=code===0&&signal===0
            root.exited=true;root.settle()
        }
    }
}
