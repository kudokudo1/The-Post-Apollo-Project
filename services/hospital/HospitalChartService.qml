import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

Scope {
    id: root

    property string patientId: ""
    property string roomId: ""
    property string sourceSessionId: ""

    property var patientEntries: []
    property var roomEntries: []
    property var patientSuggestions: []
    property var roomSuggestions: []

    readonly property bool patientLoading: patientRead.busy
    readonly property bool roomLoading: roomRead.busy
    readonly property bool patientSuggestionLoading: patientSuggestionRead.busy
    readonly property bool roomSuggestionLoading: roomSuggestionRead.busy
    property bool writing: false
    property bool suggestionWriting: false
    property string lastError: ""
    property var lastWriteResult: null
    property var lastSuggestionResult: null
    property string pendingSuggestionOperation: ""

    readonly property int patientActiveCount:
        activeCount(patientEntries)
    readonly property int roomActiveCount:
        activeCount(roomEntries)
    readonly property int pendingSuggestionCount:
        patientSuggestions.length + roomSuggestions.length
    readonly property bool loading:
        patientLoading || roomLoading
        || patientSuggestionLoading || roomSuggestionLoading

    property var allRemaining: ({})
    property var suggestionRemaining: ({})
    property bool allFailed: false
    property bool suggestionsFailed: false
    property int allTotal: 0
    property int allVerified: 0
    property int suggestionTotal: 0
    property int suggestionsVerified: 0
    property string allScope: ""
    property string suggestionScope: ""
    readonly property string readScope: JSON.stringify([patientId,roomId])
    readonly property var allLifecycle: allScope === readScope ? allLife : ({phase:"idle",progress:-1})
    readonly property var suggestionsLifecycle: suggestionScope === readScope ? suggestionLife : ({phase:"idle",progress:-1})
    RepeatOperationLifecycle {id:allLife}
    RepeatOperationLifecycle {id:suggestionLife}

    function finishAggregate(key,current,success,error) {
        if(allLife.busy && allRemaining[key]) {
            if(!current || allScope!==readScope) allLife.invalidate(allLife.ticket);
            else {
                let pending=Object.assign({},allRemaining);delete pending[key];allRemaining=pending;
                if(!success)allFailed=true;else allVerified++;
                allLife.advance(allLife.ticket,allVerified/allTotal);
                if(!Object.keys(pending).length)allLife.complete(allLife.ticket,allFailed?"failure":"success");
            }
        }
        if(suggestionLife.busy && suggestionRemaining[key]) {
            if(!current || suggestionScope!==readScope)suggestionLife.invalidate(suggestionLife.ticket);
            else {
                let pending=Object.assign({},suggestionRemaining);delete pending[key];suggestionRemaining=pending;
                if(!success)suggestionsFailed=true;else suggestionsVerified++;
                suggestionLife.advance(suggestionLife.ticket,suggestionsVerified/suggestionTotal);
                if(!Object.keys(pending).length)suggestionLife.complete(suggestionLife.ticket,suggestionsFailed?"failure":"success");
            }
        }
    }
    signal entriesRefreshed()
    signal suggestionsRefreshed()
    signal entrySaved(var entry)
    signal entryStatusChanged(var entry)
    signal suggestionDecision(string operation, var result)

    function pxArgs(args) {
        const suffix = Array.isArray(args) ? args : [];

        return [
            "bash",
            "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-chart-manager"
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

        if (message.length > 260)
            message = message.slice(0, 257) + "...";

        return "HOSPITAL CHART // " + message;
    }

    function activeCount(entries) {
        const source = Array.isArray(entries) ? entries : [];
        let count = 0;

        for (let i = 0; i < source.length; ++i) {
            if (String((source[i] || {}).status || "") === "ACTIVE")
                ++count;
        }

        return count;
    }

    function entriesForScope(scopeValue) {
        return String(scopeValue || "").toUpperCase() === "PATIENT"
            ? patientEntries
            : roomEntries;
    }

    function clear() {
        patientEntries = [];
        roomEntries = [];
        patientSuggestions = [];
        roomSuggestions = [];
        lastError = "";
    }

    function refreshPatient() {
        const id = String(patientId || "").trim();

        if (!id) {
            patientEntries = [];
            return false;
        }

        if (patientLoading)
            return false;

        lastError = "";

        return patientRead.read(id, pxArgs([
            "hospital",
            "chart-entries",
            "--scope",
            "PATIENT",
            "--patient-id",
            id,
            "--status",
            "ALL",
            "--limit",
            "200",
            "--json"
        ]));
    }

    function refreshRoom() {
        const id = String(roomId || "").trim();

        if (!id) {
            roomEntries = [];
            return false;
        }

        if (roomLoading)
            return false;

        lastError = "";

        return roomRead.read(id, pxArgs([
            "hospital",
            "chart-entries",
            "--scope",
            "ROOM",
            "--room-id",
            id,
            "--status",
            "ALL",
            "--limit",
            "200",
            "--json"
        ]));
    }

    function refreshPatientSuggestions() {
        const id = String(patientId || "").trim();

        if (!id) {
            patientSuggestions = [];
            return false;
        }

        if (patientSuggestionLoading)
            return false;

        lastError = "";
        return patientSuggestionRead.read(id, pxArgs([
            "hospital",
            "chart-suggestions",
            "--scope",
            "PATIENT",
            "--patient-id",
            id,
            "--status",
            "PENDING",
            "--limit",
            "200",
            "--json"
        ]));
    }

    function refreshRoomSuggestions() {
        const id = String(roomId || "").trim();

        if (!id) {
            roomSuggestions = [];
            return false;
        }

        if (roomSuggestionLoading)
            return false;

        lastError = "";
        return roomSuggestionRead.read(id, pxArgs([
            "hospital",
            "chart-suggestions",
            "--scope",
            "ROOM",
            "--room-id",
            id,
            "--status",
            "PENDING",
            "--limit",
            "200",
            "--json"
        ]));
    }

    function refreshSuggestions() {
        const canBegin = !patientSuggestionLoading && !roomSuggestionLoading && !suggestionLife.busy;
        const patientStarted = refreshPatientSuggestions();
        const roomStarted = refreshRoomSuggestions();
        if(canBegin && (patientStarted || roomStarted)){
            const pending={};
            if(patientStarted)pending.patientSuggestion=true;
            if(roomStarted)pending.roomSuggestion=true;
            suggestionRemaining=pending;suggestionTotal=Object.keys(pending).length;
            suggestionsFailed=false;suggestionsVerified=0;suggestionScope=readScope;
            suggestionLife.begin(readScope);
            suggestionLife.advance(suggestionLife.ticket,0);
        }
        return patientStarted || roomStarted;
    }

    function refreshAll() {
        const canBegin=!loading && !allLife.busy;
        const patientStarted = refreshPatient();
        const roomStarted = refreshRoom();
        const suggestionStarted = refreshSuggestions();
        if(canBegin && (patientStarted || roomStarted || suggestionStarted)){
            const pending={};
            if(patientStarted)pending.patient=true;
            if(roomStarted)pending.room=true;
            if(suggestionStarted && patientSuggestionLoading)pending.patientSuggestion=true;
            if(suggestionStarted && roomSuggestionLoading)pending.roomSuggestion=true;
            allRemaining=pending;allTotal=Object.keys(pending).length;
            allFailed=false;allVerified=0;allScope=readScope;
            allLife.begin(readScope);
            allLife.advance(allLife.ticket,0);
        }
        return patientStarted || roomStarted || suggestionStarted;
    }

    function promoteSuggestion(suggestionIdValue) {
        const suggestionId = String(suggestionIdValue || "").trim();

        if (!suggestionId
                || suggestionWriting
                || suggestionWriteProcess.running)
            return false;

        suggestionWriting = true;
        pendingSuggestionOperation = "PROMOTE";
        lastSuggestionResult = null;
        lastError = "";
        suggestionWriteProcess.exec(pxArgs([
            "hospital",
            "chart-suggestion-promote",
            suggestionId,
            "--operator-id",
            "operator",
            "--json"
        ]));
        return true;
    }

    function rejectSuggestion(suggestionIdValue, noteValue) {
        const suggestionId = String(suggestionIdValue || "").trim();

        if (!suggestionId
                || suggestionWriting
                || suggestionWriteProcess.running)
            return false;

        suggestionWriting = true;
        pendingSuggestionOperation = "REJECT";
        lastSuggestionResult = null;
        lastError = "";

        const args = [
            "hospital",
            "chart-suggestion-reject",
            suggestionId,
            "--operator-id",
            "operator"
        ];
        const note = String(noteValue || "").trim();
        if (note)
            args.push("--note", note);
        args.push("--json");

        suggestionWriteProcess.exec(pxArgs(args));
        return true;
    }

    function addEntry(
        scopeValue,
        kindValue,
        titleValue,
        priorityValue,
        bodyValue,
        supersedesIdValue
    ) {
        const scope = String(scopeValue || "").trim().toUpperCase();
        const body = String(bodyValue || "").trim();
        const kind =
            String(kindValue || "NOTE").trim().toUpperCase() || "NOTE";
        const title = String(titleValue || "").trim();
        const priority = Math.max(
            0,
            Math.min(100, Number(priorityValue || 50))
        );
        const supersedesId =
            String(supersedesIdValue || "").trim();

        if (writing || writeProcess.running)
            return false;

        if (scope !== "PATIENT" && scope !== "ROOM") {
            lastError = "HOSPITAL CHART // UNKNOWN SCOPE // " + scope;
            return false;
        }

        if (!body) {
            lastError = "HOSPITAL CHART // ENTRY BODY IS EMPTY";
            return false;
        }

        if (scope === "PATIENT" && !patientId) {
            lastError = "HOSPITAL CHART // NO PATIENT";
            return false;
        }

        if (scope === "ROOM" && !roomId) {
            lastError = "HOSPITAL CHART // NO ROOM";
            return false;
        }

        const args = [
            "hospital",
            "chart-entry-add",
            "--scope",
            scope,
            "--entry-kind",
            kind,
            "--title",
            title,
            "--priority",
            String(Math.round(priority)),
            "--author-role",
            "operator",
            "--author-id",
            "operator",
            "--source-type",
            "HOSPITAL_UI"
        ];

        if (scope === "PATIENT") {
            args.push("--patient-id", String(patientId));
        } else {
            args.push("--room-id", String(roomId));
        }

        if (roomId) {
            args.push("--source-room-id", String(roomId));
        }

        if (sourceSessionId) {
            args.push(
                "--source-session-id",
                String(sourceSessionId)
            );
        }

        if (supersedesId) {
            args.push("--supersedes-id", supersedesId);
        }

        args.push("--body", body, "--json");

        writing = true;
        lastWriteResult = null;
        lastError = "";
        pendingWriteOperation = "ADD";
        writeProcess.exec(pxArgs(args));
        return true;
    }

    function setEntryStatus(entryIdValue, statusValue) {
        const entryId = String(entryIdValue || "").trim();
        const status =
            String(statusValue || "").trim().toUpperCase();

        if (writing || writeProcess.running)
            return false;

        if (!entryId) {
            lastError = "HOSPITAL CHART // NO ENTRY SELECTED";
            return false;
        }

        if (["ACTIVE", "RESOLVED", "ARCHIVED"].indexOf(status) < 0) {
            lastError =
                "HOSPITAL CHART // INVALID STATUS // " + status;
            return false;
        }

        writing = true;
        lastWriteResult = null;
        lastError = "";
        pendingWriteOperation = "STATUS";
        writeProcess.exec(pxArgs([
            "hospital",
            "chart-entry-status",
            entryId,
            status,
            "--json"
        ]));
        return true;
    }

    property string pendingWriteOperation: ""

    onPatientIdChanged: {
        patientEntries = [];
        patientSuggestions = [];
        if (patientId) {
            Qt.callLater(root.refreshPatient);
            Qt.callLater(root.refreshPatientSuggestions);
        }
    }

    onRoomIdChanged: {
        roomEntries = [];
        roomSuggestions = [];
        if (roomId) {
            Qt.callLater(root.refreshRoom);
            Qt.callLater(root.refreshRoomSuggestions);
        }
    }

    HospitalRoomListRead {
        id: patientRead
        onSettled:function(scope,success,rows,error) {
            const current=scope === String(root.patientId || "").trim();
            root.finishAggregate("patient",current,success,error);
            if(!current){
                if(root.patientId)Qt.callLater(root.refreshPatient);
                return;
            }
            root.patientEntries=rows;
            if(!success)root.lastError=root.compactPxError(error);
            root.entriesRefreshed();
        }
    }

    HospitalRoomListRead {
        id: roomRead
        onSettled:function(scope,success,rows,error) {
            const current=scope === String(root.roomId || "").trim();
            root.finishAggregate("room",current,success,error);
            if(!current){
                if(root.roomId)Qt.callLater(root.refreshRoom);
                return;
            }
            root.roomEntries=rows;
            if(!success)root.lastError=root.compactPxError(error);
            root.entriesRefreshed();
        }
    }

    Process {
        id: writeProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();
                if (!body)
                    return;

                try {
                    root.lastWriteResult = JSON.parse(body);
                    root.lastError = "";
                } catch (error) {
                    root.lastWriteResult = null;
                    root.lastError = root.compactPxError(
                        body || error
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    root.lastError = root.compactPxError(detail);
            }
        }

        onExited: function(code, exitStatus) {
            const operation = root.pendingWriteOperation;
            root.writing = false;
            root.pendingWriteOperation = "";

            if (Number(code) !== 0 && !root.lastError)
                root.lastError =
                    "PX HOSPITAL CHART WRITE EXIT " + String(code);

            if (Number(code) === 0 && root.lastWriteResult) {
                if (operation === "ADD")
                    root.entrySaved(root.lastWriteResult);
                else if (operation === "STATUS")
                    root.entryStatusChanged(root.lastWriteResult);
            }

            Qt.callLater(root.refreshAll);
        }
    }


    HospitalRoomListRead {
        id: patientSuggestionRead
        onSettled:function(scope,success,rows,error) {
            const current=scope === String(root.patientId || "").trim();
            root.finishAggregate("patientSuggestion",current,success,error);
            if(!current){
                if(root.patientId)Qt.callLater(root.refreshPatientSuggestions);
                return;
            }
            root.patientSuggestions=rows;
            if(!success)root.lastError=root.compactPxError(error);
            root.suggestionsRefreshed();
        }
    }

    HospitalRoomListRead {
        id: roomSuggestionRead
        onSettled:function(scope,success,rows,error) {
            const current=scope === String(root.roomId || "").trim();
            root.finishAggregate("roomSuggestion",current,success,error);
            if(!current){
                if(root.roomId)Qt.callLater(root.refreshRoomSuggestions);
                return;
            }
            root.roomSuggestions=rows;
            if(!success)root.lastError=root.compactPxError(error);
            root.suggestionsRefreshed();
        }
    }

    Process {
        id: suggestionWriteProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();
                if (!body)
                    return;
                try {
                    root.lastSuggestionResult = JSON.parse(body);
                    root.lastError = "";
                } catch (error) {
                    root.lastSuggestionResult = null;
                    root.lastError = root.compactPxError(body || error);
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    root.lastError = root.compactPxError(detail);
            }
        }

        onExited: function(code, exitStatus) {
            const operation = root.pendingSuggestionOperation;
            root.suggestionWriting = false;
            root.pendingSuggestionOperation = "";

            if (Number(code) !== 0 && !root.lastError)
                root.lastError =
                    "PX HOSPITAL CHART SUGGESTION WRITE EXIT "
                    + String(code);

            if (Number(code) === 0 && root.lastSuggestionResult)
                root.suggestionDecision(
                    operation,
                    root.lastSuggestionResult
                );

            Qt.callLater(root.refreshAll);
        }
    }

    Component.onCompleted: refreshAll()
}
