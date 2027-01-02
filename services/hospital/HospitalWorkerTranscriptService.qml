import QtQuick
import Quickshell
import Quickshell.Io

// Hospital worker transcript: read-only durable Room messages by exact Room ID.
// Never sends a turn, binds a Room, or creates an agent session.
Scope {
    id: root
    property string roomId: ""
    property string requestedRoomId: ""
    property var messages: []
    readonly property bool loading: readProcess.busy
    readonly property alias readLifecycle: readProcess.lifecycle
    property string lastError: ""
    property bool refreshQueued: false
    property int messageLimit: 100

    signal refreshed()

    function refresh() {
        const wanted = String(root.roomId || "").trim();
        if (!wanted) {
            if (!loading) {
                messages = [];
                lastError = "";
            } else {
                refreshQueued = true;
            }
            return false;
        }
        if (!readProcess.available) {
            refreshQueued = true;
            return false;
        }
        requestedRoomId = wanted;
        messages = [];
        lastError = "";
        refreshQueued = false;
        return readProcess.read(wanted,[
            "bash",
            "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-worker-transcript",
            "hospital", "messages", wanted,
            "--limit", String(Math.max(1, Math.min(100, messageLimit))),
            "--json"
        ]);
    }

    onRoomIdChanged: refresh()

    HospitalRoomListRead {
        id:readProcess
        validateRows:function(rows,scope){
            if(rows.some(row=>String((row||{}).roomId||"")!==scope))
                throw Error("ROOM MESSAGES // FOREIGN ROOM");
            return rows;
        }
        onSettled:function(requested,success,rows,error) {
            root.requestedRoomId="";
            if(requested === String(root.roomId || "").trim()) {
                root.messages=rows;
                root.lastError=success?"":"ROOM MESSAGES // "+String(error).slice(0,260);
                root.refreshed();
            }
            if(root.refreshQueued || requested!==String(root.roomId||"").trim()) {
                root.refreshQueued=false;Qt.callLater(root.refresh);
            }
        }
    }
}
