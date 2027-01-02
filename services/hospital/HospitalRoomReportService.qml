import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property string roomId: ""
    property var reports: []
    readonly property bool loading: roomRead.busy
    readonly property var refreshLifecycle: roomRead.scope === String(roomId || "").trim() ? roomRead.lifecycle : ({phase:"idle",progress:-1})
    property string lastError: ""

    readonly property var latestReport:
        reports.length > 0
        ? reports[reports.length - 1]
        : null

    readonly property int reportCount:
        reports.length

    signal reportsRefreshed()

    function pxArgs(args) {
        const suffix = Array.isArray(args) ? args : [];

        return [
            "bash",
            "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-room-reports"
        ].concat(suffix);
    }

    function compactPxError(value) {
        const detail = String(value || "").trim();

        if (!detail)
            return "";

        const lower = detail.toLowerCase();
        if (lower.indexOf("unknown command hospital") >= 0
                || lower.indexOf("post-apollo px control bus") >= 0)
            return "PX RUNTIME OUT OF DATE // UPDATE POST-APOLLO DEV EXPERIENCE";

        const rows = detail.split("\n").map(function(row) {
            return String(row || "").trim();
        }).filter(function(row) {
            return row.length > 0;
        });

        let message =
            rows.length > 0
            ? rows[rows.length - 1]
            : detail;

        if (message.length > 240)
            message = message.slice(0, 237) + "...";

        return "ROOM REPORTS // " + message;
    }

    function clear() {
        reports = [];
        lastError = "";
    }

    function refresh() {
        const id = String(roomId || "").trim();

        if (!id) {
            clear();
            return false;
        }

        if (loading)
            return false;

        lastError = "";

        return roomRead.read(id, pxArgs([
            "hospital",
            "room-reports",
            id,
            "--limit",
            "50",
            "--json"
        ]));
    }

    onRoomIdChanged: {
        clear();

        if (roomId)
            Qt.callLater(root.refresh);
    }

    HospitalRoomListRead {
        id: roomRead
        onSettled:function(scope,success,rows,error) {
            if (scope !== String(root.roomId || "").trim()) {
                // Existing room-selection read was refused while the old
                // child drained; only now can the selected room be read.
                if(root.roomId)Qt.callLater(root.refresh);
                return;
            }
            root.reports=rows;
            root.lastError=success?"":root.compactPxError(error);
            root.reportsRefreshed();
        }
    }

    Component.onCompleted: {
        if (roomId)
            refresh();
    }
}
