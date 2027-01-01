import QtQuick
import Quickshell
import Quickshell.Io

// Metadata-only browse while the physical Radio player is absent. This
// never selects an audio device, starts a player, or acquires a relay.
Scope {
    id: directory
    property bool active: false
    property bool internetReady: false
    property bool usingResults: false
    property var items: []
    property string nextCursor: ""
    property string query: ""
    property string status: ""
    property int generation: 0
    readonly property bool busy: worker.running
    onActiveChanged: if (!active) clear()
    onInternetReadyChanged: if (!internetReady) clear()
    function clear() {
        ++generation; usingResults=false; items=[]; nextCursor=""; query=""; status="";
        if (worker.running) worker.running=false;
    }
    function search(term, cursor="") {
        if (!active || !internetReady || busy) return false;
        ++generation;
        usingResults=true; items=[]; nextCursor=""; query=term; status="RADIO / SEARCHING DIRECTORY";
        worker.generation=generation;
        const args=["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_radio_directory.py"),"--query="+term];
        if (cursor) args.push("--cursor="+cursor);
        worker.exec(args); return true;
    }
    function contains(ref) {
        return usingResults && internetReady && ref?.source==="radio-browser" && ref?.kind==="station"
            && items.some(row=>row.ref?.id===ref.id);
    }
    Process {
        id: worker
        property int generation: -1
        stdout: StdioCollector { id: output }
        onExited: (code,status) => {
            if (generation!==directory.generation || !directory.active || !directory.internetReady) return;
            let result=null;
            try { result=JSON.parse(output.text); } catch (_) {}
            directory.items=code===0 && result?.ok===true && Array.isArray(result.browse?.items)
                ? result.browse.items : [];
            directory.nextCursor=code===0 && result?.ok===true ? String(result?.browse?.nextCursor ?? "") : "";
            directory.status=code!==0 || result?.ok!==true ? "RADIO DIRECTORY / "+(result?.error || "UNAVAILABLE")
                : directory.items.length ? "RADIO / A LOADS / PLAY SEPARATELY" : "RADIO / NO RESULTS";
        }
    }
}
