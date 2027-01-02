import QtQuick
import Quickshell
import Quickshell.Io

// Read-only Assignment selector for a pinned Hospital Room.
// No attachment, creation, activation, or approval commands.
Scope {
    id: root
    property string roomId: ""
    property string requestedRoomId: ""
    property var assignments: []
    property bool loaded: false
    readonly property bool loading: listRead.busy
    readonly property alias readLifecycle: listRead.lifecycle
    property bool retryPending: false
    property string lastError: ""

    function refresh() {
        const id = String(roomId || "").trim();
        if (!id) {
            assignments = [];
            loaded = false;
            lastError = "";
            return false;
        }
        if (!listRead.available) {
            retryPending = true;
            return false;
        }
        requestedRoomId = id;
        retryPending = false;
        loaded = false;
        assignments = [];
        lastError = "";
        return listRead.read(id,[
            "bash", "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
            + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
            + 'exec "$px" "$@"',
            "hospital-attach-preview",
            "hospital", "assignments",
            "--room-id", id, "--status", "ALL", "--limit", "200", "--json"
        ]);
    }

    onRoomIdChanged: Qt.callLater(root.refresh)

    HospitalRoomListRead {
        id:listRead
        validateRows:function(rows,scope){
            if(rows.some(row=>String((row||{}).roomId||"")!==scope))
                throw Error("PX returned foreign Room Assignments");
            return rows;
        }
        onSettled:function(requested,success,rows,error) {
            if(requested===String(root.roomId||"").trim()){
                root.assignments=rows;
                root.loaded=success;
                root.lastError=success?"":"PX ASSIGNMENTS // "+String(error).slice(0,180);
            }
            if(root.retryPending || requested!==String(root.roomId||"").trim()) {
                root.retryPending=false;Qt.callLater(root.refresh);
            }
        }
    }
}
