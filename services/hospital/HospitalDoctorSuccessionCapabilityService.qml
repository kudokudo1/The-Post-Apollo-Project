import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import "HospitalDoctorSuccessionCapabilityPolicy.js" as CapabilityPolicy

// A lazy, read-only local PX --help probe for the existing RECOVER ROOM view.
// Never runs session-succeed, confirms replacement, creates a Session or
// treats a detected command as authenticated operator authority.
Scope {
    id: root
    property bool enabled: false
    property bool checking: false
    readonly property alias readLifecycle: readLife
    RepeatOperationLifecycle{id:readLife}
    property bool capabilityBusy:false
    property bool probeStdoutSeen:false
    property bool probeStderrSeen:false
    property bool probeExitSeen:false
    property int probeExitCode:-1
    property bool checked: false
    property bool supported: false
    property bool pendingRefresh: false
    property string reason: "PX SUCCESSION SUPPORT // NOT CHECKED"
    property string detail: ""

    function refresh() {
        if (!enabled)
            return false;
        // The previous probe may have started for a different view lifecycle.
        // Discard its response and re-probe rather than promoting stale output.
        checked = false;
        supported = false;
        detail = "";
        if (capabilityBusy || capabilityProcess.running) {
            if(readLife.busy)readLife.invalidate(readLife.ticket);
            pendingRefresh = true;
            reason = "PX SUCCESSION SUPPORT // RECHECK PENDING";
            return false;
        }
        pendingRefresh = false;
        readLife.begin("succession-help");
        capabilityBusy=true;probeStdoutSeen=false;probeStderrSeen=false;probeExitSeen=false;probeExitCode=-1;
        capabilityProcess.outputText="";capabilityProcess.errorText="";
        checking = true;
        reason = "PX SUCCESSION SUPPORT // CHECKING";
        try { capabilityProcess.exec([
            "bash", "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-succession-capability",
            "agent", "session-succeed", "--help"
        ]); }catch(e){
            capabilityProcess.errorText=String(e);probeExitCode=-1;
            probeStdoutSeen=true;probeStderrSeen=true;probeExitSeen=true;finishCapability();
            return false;
        }
        return true;
    }

    onEnabledChanged: {
        if (enabled)
            Qt.callLater(root.refresh);
        else {
            if(readLife.busy)readLife.invalidate(readLife.ticket);
            checked = false;
            supported = false;
            checking = false;
            pendingRefresh = false;
            reason = "PX SUCCESSION SUPPORT // NOT CHECKED";
            detail = "";
        }
    }

    function finishCapability() {
        if(!capabilityBusy || !probeStdoutSeen || !probeStderrSeen || !probeExitSeen)return;
        capabilityBusy=false;
        const result=CapabilityPolicy.evaluate(String(capabilityProcess.errorText).trim() ? -1 : probeExitCode,capabilityProcess.outputText,capabilityProcess.errorText);
        capabilityProcess.outputText="";capabilityProcess.errorText="";
        if (!root.enabled) return;
        if(pendingRefresh){pendingRefresh=false;Qt.callLater(root.refresh);return;}
        supported=result.supported;reason=result.reason;detail=result.detail;checked=true;checking=false;
        if(readLife.busy)readLife.complete(readLife.ticket,result.supported?"success":"failure");
    }
    Process {
        id:capabilityProcess
        property string outputText:""
        property string errorText:""
        stdout:StdioCollector{onStreamFinished:{capabilityProcess.outputText=String(text||"");root.probeStdoutSeen=true;root.finishCapability();}}
        stderr:StdioCollector{onStreamFinished:{capabilityProcess.errorText=String(text||"");root.probeStderrSeen=true;root.finishCapability();}}
        onExited:function(code,exitStatus){root.probeExitCode=Number(exitStatus)===0?Number(code):-1;root.probeExitSeen=true;root.finishCapability();}
    }
}
