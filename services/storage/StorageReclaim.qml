pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.time

// Single owner outlives the Storage view and its changing telemetry delegates.
Scope {
    id: owner
    readonly property string helperPath: "/usr/libexec/post-apollo-btrfs-reclaim"
    readonly property string policyPath: "/usr/share/polkit-1/actions/org.postapollo.storage.reclaim.policy"
    property bool ready: false
    property bool checked: false
    property bool busy: false
    property bool waiting: false
    property string armedKey: ""
    property string targetKey: ""
    property string targetMount: ""
    property string targetFsid: ""
    property int targetMountId: 0
    property string feedback: ""
    property string capacityOutcome: ""
    property int revision: 0
    property bool outputDone: false
    property bool exitDone: false
    property int exitCode: -1
    property string output: ""
    property bool checkOutputDone: false
    property bool checkExitDone: false
    property bool checkReady: false
    property bool checkExitOk: false

    function key(volume) {
        if (!volume || volume.state !== "available" || typeof volume.mount !== "string"
                || !volume.mount.startsWith("/") || volume.mount.length > 4096
                || typeof volume.id !== "string" || !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(volume.id)
                || !Number.isInteger(volume.mountId) || volume.mountId <= 0
                || volume.mountId > 2147483647) return "";
        return volume.id + ":" + volume.mountId + ":" + volume.mount;
    }
    function disarm() { armedKey = ""; armTimeout.stop(); }
    function checkHost() {
        if (probe.running || busy) return;
        checked = false; ready = false;
        checkOutputDone = false; checkExitDone = false; checkReady = false; checkExitOk = false;
        // Probe only root-owned, fixed installed paths. The script here is
        // unprivileged; never executed by pkexec.
        probe.exec(["/usr/bin/python3","-I","-B","-c",
            "import json,os,stat,subprocess,sys\n"
            +"def trusted(p):\n"
            +"  leaf=True\n"
            +"  while True:\n"
            +"    s=os.lstat(p)\n"
            +"    if s.st_uid!=0 or s.st_mode&0o022 or (not stat.S_ISREG(s.st_mode) if leaf else not stat.S_ISDIR(s.st_mode)): return False\n"
            +"    if p=='/': return True\n"
            +"    p=os.path.dirname(p); leaf=False\n"
            +"try:\n"
            +"  if not all(trusted(p) for p in sys.argv[1:]): raise ValueError()\n"
            +"  p=subprocess.run([sys.argv[1],'probe'],capture_output=True,text=True,timeout=3)\n"
            +"  r=json.loads(p.stdout); print(json.dumps({'ready':p.returncode==0 and r=={'version':2,'state':'ready'}}))\n"
            +"except (OSError,ValueError,subprocess.SubprocessError): print('{\"ready\":false}')\n",
            helperPath, policyPath, "/usr/bin/pkexec"]);
    }
    function finishProbe() {
        if (!checkOutputDone || !checkExitDone) return;
        checked = true; ready = checkReady && checkExitOk;
    }
    function press(volume) {
        const k=key(volume);
        if (!k || !ready || busy || TimeSettings.externalSystemAuthBusy
                || TimeSettings.authSessionActive || TimeSettings.resyncAuthPending || TimeSettings.timezoneAuthPending) return;
        if (armedKey!==k) {
            armedKey=k; armTimeout.restart(); return;
        }
        disarm();
        targetKey=k; targetMount=volume.mount; targetFsid=volume.id; targetMountId=volume.mountId;
        outputDone=false; exitDone=false; exitCode=-1; output="";
        TimeSettings.externalSystemAuthBusy=true;
        busy=true; capacityOutcome=""; feedback="WAITING FOR SYSTEM AUTHORIZATION"; waiting=true;
        if (waiting) agentTimeout.restart();
    }
    function agentReady() {
        if (!busy || !waiting || operation.running) return;
        if (TimeSettings.authSessionActive || TimeSettings.resyncAuthPending || TimeSettings.timezoneAuthPending) {
            cancelWaiting("ANOTHER SYSTEM AUTHORIZATION IS ACTIVE"); return;
        }
        agentTimeout.stop(); waiting=false;
        feedback="AUTHORIZE // RECLAIM EMPTY DATA GROUPS";
        operation.exec(["/usr/bin/pkexec","--disable-internal-agent",helperPath,
            "reclaim-empty-data",targetMount,targetFsid,String(targetMountId)]);
    }
    function cancelWaiting(reason) {
        if (!waiting) return;
        agentTimeout.stop(); waiting=false; busy=false;
        TimeSettings.externalSystemAuthBusy=false; feedback=reason;
    }
    function validCount(n) { return Number.isSafeInteger(n)&&n>=0; }
    function bytes(value) {
        const units=["B","KiB","MiB","GiB","TiB"]; let i=0;
        while(i<units.length-1&&value>=1024){value/=1024;i++;}
        return value.toFixed(Number.isInteger(value)?0:2)+" "+units[i];
    }
    function finish() {
        if (!outputDone || !exitDone) return;
        let r={};
        try { r=JSON.parse(output); } catch (_) {}
        const delta=r.afterBytes-r.beforeBytes
        const expectedOutcome=delta>0?"gained":delta<0?"decreased":"no-change"
        const verified=exitCode===0 && r.version===2 && r.state==="completed"
            && r.fsid===targetFsid && r.mountId===targetMountId
            && [r.beforeBytes,r.afterBytes,r.expectedGroups,r.consideredGroups,r.completedGroups,r.dataUsedBytes].every(validCount)
            && r.dataUsedBytes>0 && Number.isSafeInteger(r.deltaBytes)
            && r.deltaBytes===delta && r.capacityOutcome===expectedOutcome;
        capacityOutcome="";
        if(verified) {
            capacityOutcome=expectedOutcome;
            const change=delta>0?"UNALLOCATED GAINED +"+bytes(delta)
                : delta<0?"WARNING // UNALLOCATED DECREASED -"+bytes(-delta)
                : "NO UNALLOCATED SPACE GAINED";
            feedback="BALANCE COMPLETED // "+r.completedGroups+" GROUPS PROCESSED // "+change
                +" // "+bytes(r.beforeBytes)+" → "+bytes(r.afterBytes)
                +(delta<0?" // NO AUTOMATIC RETRY":"");
        }
        else if(exitCode===126) feedback="AUTHORIZATION CANCELLED";
        else if(r.version===2 && r.state==="empty-data-pool" && r.dataUsedBytes===0 && validCount(r.unallocatedBytes)) {
            capacityOutcome="refused";
            feedback="EMPTY DATA POOL // NOT STARTED; KERNEL MAY ALLOCATE A REPLACEMENT CHUNK";
        }
        else if(r.version===2 && r.state==="balance-already-exists") feedback="BALANCE ALREADY EXISTS // NOT STARTED";
        else if(r.version===2 && r.state==="stale-target") feedback="VOLUME CHANGED // NOT STARTED";
        else if(r.version===2 && r.state==="exclusive-operation-active") feedback="DEVICE OPERATION ACTIVE // NOT STARTED";
        else if(r.version===2 && ["status-unavailable","unsupported-allocation","read-only","preflight-unavailable"].includes(r.state))
            feedback="PREFLIGHT REFUSED // NOT STARTED";
        else feedback="OUTCOME NOT VERIFIED // RECHECK VOLUME; NO AUTO RETRY";
        busy=false; TimeSettings.externalSystemAuthBusy=false; revision++;
    }
    Timer { id:armTimeout; interval:20000; onTriggered:owner.disarm() }
    Timer { id:agentTimeout; interval:6000; onTriggered:owner.cancelWaiting("NATIVE AUTHORIZATION AGENT UNAVAILABLE") }
    Process {
        id:probe
        stdout:StdioCollector { onStreamFinished:{
            try { owner.checkReady=JSON.parse(text).ready===true; } catch (_) { owner.checkReady=false; }
            owner.checkOutputDone=true; owner.finishProbe();
        } }
        onExited:function(code,status) { owner.checkExitOk=code===0&&status===0;owner.checkExitDone=true;owner.finishProbe(); }
    }
    Process {
        id:operation
        stdout:StdioCollector { onStreamFinished:{owner.output=text.slice(-4096);owner.outputDone=true;owner.finish();} }
        onExited:function(code,status){owner.exitCode=status===0?code:-1;owner.exitDone=true;owner.finish();}
    }
}
