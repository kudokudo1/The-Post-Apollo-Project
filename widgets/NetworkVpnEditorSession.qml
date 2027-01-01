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
    // A native provider must explicitly acknowledge its mapped GTK dialog.
    // Before that, the dashboard remains available as a launch-status surface.
    property bool editorReady: false
    property bool cancelRequested: false
    readonly property bool canCancelOpening: busy && awaiting && !editorReady && !cancelRequested
    signal saved(string mode)
    function begin(selected,exact) {
        if (busy || hold || typeof selected!=="string" || !selected.startsWith("vpn-")) return false
        mode=selected;receipt=exact;status="OPENING INSTALLED VPN EDITOR"
        awaiting=true;exited=false;received=false;exitOk=false;code="";editorReady=false;cancelRequested=false
        openingDeadline.restart();editor.running=true
        return true
    }
    function cancelOpening() {
        if (!canCancelOpening) return false
        cancelRequested=true;openingDeadline.stop()
        status="CANCELLING VPN EDITOR // WAIT FOR OUTCOME"
        editor.running=false
        exitDeadline.restart()
        return true
    }
    function acceptLine(line) {
        if(!awaiting)return
        let value=""
        try { value=String(JSON.parse(line).code??"") } catch(_) {}
        if(value==="EDITOR_READY"&&!received&&!cancelRequested){
            editorReady=true;openingDeadline.stop()
            status="VPN EDITOR OPEN // SAVE OR CANCEL IN PROVIDER"
            return
        }
        if(received||value==="EDITOR_READY")return
        received=true;code=value;settle()
    }
    function settle() {
        if (!awaiting || !exited || !received) return
        openingDeadline.stop();exitDeadline.stop()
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
        receipt=null;editorReady=false;cancelRequested=false;awaiting=false
        if(result==="SAVED_INACTIVE"||result==="SAVED_EXISTING")saved(mode)
    }
    Process {
        id: editor
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/vpn_editor.py"),root.mode,JSON.stringify(root.receipt)]
        stdout:SplitParser {
            splitMarker:"\n"
            onRead:line=>root.acceptLine(line)
        }
        onExited:(code,signal)=>{
            root.exitOk=code===0&&signal===0
            root.exited=true;root.settle()
            if(root.awaiting)exitDeadline.restart()
        }
        onRunningChanged:if(!running&&root.awaiting)exitDeadline.restart()
    }
    Timer {
        id:openingDeadline;interval:12000;repeat:false
        onTriggered:if(root.canCancelOpening)root.status="VPN EDITOR NOT CONFIRMED // CANCEL OPENING OR CHECK WINDOWS"
    }
    Timer {
        id:exitDeadline;interval:350;repeat:false
        onTriggered:{
            // A crashed/refused process may have no terminal line. Never
            // leave Network blocked forever or silently retry an unknown save.
            if(!root.awaiting||editor.running)return
            if(!root.exited){root.exited=true;root.exitOk=false}
            if(!root.received){root.received=true;root.code=""}
            root.settle()
        }
    }
}
