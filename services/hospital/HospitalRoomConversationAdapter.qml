import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: adapter

    property var conversations: []
    property bool loading: false
    property string error: ""

    property string selectedConversationId: ""
    property string activeSessionId: ""
    property string doctorId: ""
    property string providerId: ""
    property string workingDirectory: ""

    property var roomSessions: []
    property bool sessionsLoading: false
    property string sessionsError: ""
    property string sessionLookupRoomId: ""
    property bool continueAfterSessionDiscovery: false
    property string queuedSessionDiscoveryRoomId: ""
    property bool queuedSessionContinue: false

    property var messages: []
    property bool messagesLoading: false
    property string messagesError: ""
    property bool messageRefreshPending: false
    // Read-only source receipt for transcript export. Existing message view
    // delivery remains unchanged; only a completed matching-room read earns
    // admission to copy the loaded model as a structured transcript.
    property string messageReadRoomId: ""
    property string messageReceiptRoomId: ""
    property bool messageReadResultAccepted: false
    property double messageSelectionEpoch:0
    property double messageReadEpoch:-1
    readonly property bool transcriptRowsCurrent:messageReceiptRoomId!==""
        &&messageReceiptRoomId===selectedConversationId&&!messagesProcess.running
        &&!messageRefreshPending&&!messagesLoading&&messagesError===""
    onSelectedConversationIdChanged:{
        messageReceiptRoomId="";
        messageSelectionEpoch++;
    }
    onMessagesChanged:{
        messageReceiptRoomId="";
        messageReadResultAccepted=false;
    }

    property bool sending: false
    property string sendError: ""
    property int sendSuccessSerial: 0

    property bool creatingSession: false
    property string sessionError: ""
    property var createdSessionResult: null
    property string pendingTurnBody: ""
    property string pendingTurnRoomId: ""
    property string turnBody: ""
    property var lastTurnResult: null

    property var liveStreamEvents: []
    property string liveStreamText: ""
    property string liveStreamError: ""
    property bool liveStreamLoading: false
    property string liveStreamSessionId: ""

    property int messageLimit: 100
    property string operatorId: "operator"

    property bool bindingRoom: false
    property string bindError: ""
    property string bindingRoomId: ""
    property var boundRoomResult: null
    property var queuedRoomBinding: null

    signal messageSent
    signal roomBound(var room)
    signal sessionResolved(string sessionId)
    signal turnCompleted(var result)

    function pxArgs(args) {
        const suffix = Array.isArray(args) ? args : [];
        return [
            "bash",
            "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-room-conversation"
        ].concat(suffix);
    }

    function compactPxError(value, context) {
        const detail = String(value || "").trim();

        if (!detail)
            return "";

        const lower = detail.toLowerCase();

        if (lower.indexOf("unknown command hospital") >= 0
                || lower.indexOf("unknown command agent") >= 0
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

        const prefix = String(context || "").trim();
        return prefix ? prefix + " // " + message : message;
    }

    function bindRoom(roomValue) {
        const room = roomValue || {};
        const roomId = String(room.id || room.roomId || "").trim();
        const repository = String(room.repository || "").trim();

        if (!roomId || !repository) {
            bindError = "HOSPITAL ROOM BIND // ROOM AND REPOSITORY REQUIRED";
            return false;
        }

        if (bindProcess.running || bindingRoom) {
            queuedRoomBinding = Object.assign({}, room);
            return false;
        }

        selectedConversationId = roomId;
        bindingRoom = true;
        bindingRoomId = roomId;
        boundRoomResult = null;
        bindError = "";

        const args = [
            "hospital",
            "room-bind",
            roomId,
            "--repository",
            repository
        ];

        const patientId = String(room.patientId || "").trim();
        const patientLabel = String(room.patientLabel || "").trim();
        const team = String(room.team || roomId).trim();
        const branch = String(room.branch || "").trim();
        const bedPath = String(room.bedPath || "").trim();
        const roomDoctorId = String(room.doctorId || "").trim();
        const roomProviderId = String(room.providerId || "").trim();
        const assignmentId = String(room.assignmentId || "").trim();

        if (patientId) {
            args.push("--patient-id");
            args.push(patientId);
        }

        if (patientLabel) {
            args.push("--patient-label");
            args.push(patientLabel);
        }

        if (team) {
            args.push("--team");
            args.push(team);
        }

        if (branch) {
            args.push("--branch");
            args.push(branch);
        }

        if (bedPath) {
            args.push("--bed-path");
            args.push(bedPath);
        }

        if (roomDoctorId) {
            args.push("--doctor-id");
            args.push(roomDoctorId);
        }

        if (roomProviderId) {
            args.push("--provider-id");
            args.push(roomProviderId);
        }

        if (assignmentId) {
            args.push("--assignment-id");
            args.push(assignmentId);
        }

        args.push("--json");
        bindProcess.exec(pxArgs(args));
        return true;
    }

    function runQueuedRoomBind() {
        const next = queuedRoomBinding;

        if (!next)
            return;

        queuedRoomBinding = null;
        Qt.callLater(function() {
            adapter.bindRoom(next);
        });
    }

    function refresh() {
        if (roomsProcess.running)
            return false;

        loading = true;
        error = "";
        roomsProcess.exec(pxArgs([
            "hospital",
            "rooms",
            "--json"
        ]));
        return true;
    }

    function loadMessages(conversationId) {
        const roomId = String(conversationId || "").trim();

        if (!roomId)
            return false;

        selectedConversationId = roomId;
        messages = [];
        refreshMessages();
        discoverSession(roomId, false);
        return true;
    }

    function refreshMessages() {
        const roomId = String(selectedConversationId || "").trim();

        if (!roomId)
            return false;

        if (messagesProcess.running) {
            messageRefreshPending = true;
            return false;
        }

        if (messages.length === 0)
            messagesLoading = true;

        messagesError = "";
        messageReceiptRoomId = "";
        messageReadRoomId = roomId;
        messageReadEpoch = messageSelectionEpoch;
        messageReadResultAccepted = false;
        messagesProcess.exec(pxArgs([
            "hospital",
            "messages",
            roomId,
            "--limit",
            String(Math.max(1, Math.min(500, messageLimit))),
            "--json"
        ]));
        return true;
    }

    function compatibleSession(rows) {
        const source = Array.isArray(rows) ? rows : [];
        const wantedProvider = String(providerId || "").trim();
        const wantedDoctor = String(doctorId || "").trim();

        for (let i = 0; i < source.length; ++i) {
            const row = source[i] || {};
            const status = String(row.status || "").toUpperCase();

            if (status === "COMPLETE" || status === "FAILED")
                continue;

            if (wantedProvider
                    && String(row.providerId || "") !== wantedProvider)
                continue;

            if (wantedDoctor
                    && String(row.doctorId || "") !== wantedDoctor)
                continue;

            return row;
        }

        return null;
    }

    function discoverSession(roomIdValue, continueAfter) {
        const roomId = String(roomIdValue || "").trim();

        if (!roomId)
            return false;

        if (sessionsProcess.running || sessionsLoading) {
            queuedSessionDiscoveryRoomId = roomId;
            queuedSessionContinue =
                queuedSessionContinue || !!continueAfter;
            return false;
        }

        sessionsLoading = true;
        sessionsError = "";
        sessionLookupRoomId = roomId;
        continueAfterSessionDiscovery = !!continueAfter;

        sessionsProcess.exec(pxArgs([
            "hospital",
            "sessions",
            "--room-id",
            roomId,
            "--json"
        ]));
        return true;
    }

    function runQueuedSessionDiscovery() {
        const roomId = queuedSessionDiscoveryRoomId;
        const shouldContinue = queuedSessionContinue;

        queuedSessionDiscoveryRoomId = "";
        queuedSessionContinue = false;

        if (!roomId)
            return;

        Qt.callLater(function() {
            adapter.discoverSession(roomId, shouldContinue);
        });
    }

    function createSessionForPendingTurn() {
        const roomId = String(pendingTurnRoomId || selectedConversationId || "").trim();
        const provider = String(providerId || "").trim();
        const doctor = String(doctorId || "").trim();
        const cwd = String(workingDirectory || "").trim();

        if (!roomId || !provider || !doctor || !cwd) {
            sending = false;
            sessionError =
                "HOSPITAL DOCTOR SESSION // ROOM, DOCTOR, PROVIDER, AND BED REQUIRED";
            sendError = sessionError;
            pendingTurnBody = "";
            pendingTurnRoomId = "";
            return false;
        }

        if (sessionCreateProcess.running || creatingSession)
            return false;

        creatingSession = true;
        sessionError = "";
        createdSessionResult = null;

        sessionCreateProcess.exec(pxArgs([
            "agent",
            "session-create",
            "--room-id",
            roomId,
            "--doctor-id",
            doctor,
            "--provider-id",
            provider,
            "--working-directory",
            cwd,
            "--json"
        ]));
        return true;
    }

    function runPendingTurn() {
        const sessionId = String(activeSessionId || "").trim();
        const body = String(pendingTurnBody || "");
        const cwd = String(workingDirectory || "").trim();

        if (!sessionId || !body) {
            sending = false;
            sendError = "HOSPITAL DOCTOR TURN // SESSION OR MESSAGE MISSING";
            return false;
        }

        if (turnProcess.running)
            return false;

        turnBody = body;
        lastTurnResult = null;
        sendError = "";

        const args = [
            "agent",
            "turn",
            sessionId,
            "--prompt-json-stdin",
            "--author-id",
            String(operatorId || "operator"),
            "--message-type",
            "chat"
        ];

        if (cwd) {
            args.push("--working-directory");
            args.push(cwd);
        }

        args.push("--json");
        turnProcess.exec(pxArgs(args));
        return true;
    }

    function clearLiveStream() {
        liveStreamEvents = [];
        liveStreamText = "";
        liveStreamError = "";
        liveStreamLoading = false;
        liveStreamSessionId = "";
    }

    function rebuildLiveStream(rows) {
        const source = Array.isArray(rows) ? rows : [];
        let turnStart = -1;

        for (let i = source.length - 1; i >= 0; --i) {
            if (String((source[i] || {}).type || "") === "turn.started") {
                turnStart = i;
                break;
            }
        }

        if (turnStart < 0) {
            liveStreamEvents = [];
            liveStreamText = "";
            return false;
        }

        const streamRows = [];
        const parts = [];

        for (let i = turnStart + 1; i < source.length; ++i) {
            const row = source[i] || {};
            const eventType = String(row.type || "");

            if (eventType !== "provider.stream")
                continue;

            const payload = row.payload || {};
            const streamName = String(payload.stream || "");

            if (streamName && streamName !== "stdout")
                continue;

            const text = String(payload.text || "").trim();
            if (!text)
                continue;

            streamRows.push(row);

            if (parts.length === 0 || parts[parts.length - 1] !== text)
                parts.push(text);
        }

        let preview = parts.join("\n");
        if (preview.length > 8000)
            preview = preview.slice(preview.length - 8000);

        liveStreamEvents = streamRows;
        liveStreamText = preview;
        return streamRows.length > 0;
    }

    function refreshLiveStream() {
        const id = String(activeSessionId || "").trim();

        if (!sending || !id || liveStreamProcess.running || liveStreamLoading)
            return false;

        liveStreamLoading = true;
        liveStreamError = "";
        liveStreamSessionId = id;

        liveStreamProcess.exec(pxArgs([
            "hospital",
            "events",
            id,
            "--limit",
            "160",
            "--json"
        ]));
        return true;
    }

    function sendMessage(conversationId, textValue) {
        const roomId = String(conversationId || "").trim();
        const body = String(textValue || "").trim();

        if (!roomId || !body || sending || turnProcess.running)
            return false;

        clearLiveStream();
        sending = true;
        sendError = "";
        sessionError = "";
        pendingTurnRoomId = roomId;
        pendingTurnBody = body;

        if (activeSessionId)
            return runPendingTurn();

        discoverSession(roomId, true);
        return true;
    }

    function maybeRefreshSelectedRoom() {
        if (selectedConversationId)
            refreshMessages();
        refresh();
    }

    function resetResolvedSession() {
        activeSessionId = "";
        roomSessions = [];

        if (selectedConversationId)
            discoverSession(selectedConversationId, false);
    }

    onProviderIdChanged: resetResolvedSession()
    onDoctorIdChanged: resetResolvedSession()

    Process {
        id: bindProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    adapter.boundRoomResult = JSON.parse(body);
                } catch (parseError) {
                    adapter.bindError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL ROOM BIND"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.bindError = adapter.compactPxError(
                        detail,
                        "HOSPITAL ROOM BIND"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            const roomId = adapter.bindingRoomId;
            adapter.bindingRoom = false;
            adapter.bindingRoomId = "";

            if (Number(code) === 0
                    && !adapter.bindError
                    && adapter.boundRoomResult) {
                adapter.roomBound(adapter.boundRoomResult);
                adapter.refresh();

                if (adapter.selectedConversationId === roomId) {
                    adapter.refreshMessages();
                    adapter.discoverSession(roomId, false);
                }
            } else if (!adapter.bindError) {
                adapter.bindError = "PX HOSPITAL ROOM BIND EXIT " + String(code);
            }

            adapter.runQueuedRoomBind();
        }
    }

    Process {
        id: roomsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                try {
                    const result = JSON.parse(body || "[]");

                    if (!Array.isArray(result))
                        throw new Error("PX Hospital rooms returned non-array data");

                    adapter.conversations = result;
                    adapter.error = "";
                } catch (parseError) {
                    adapter.error = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL CONVERSATION ROOMS"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.error = adapter.compactPxError(
                        detail,
                        "HOSPITAL CONVERSATION"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            adapter.loading = false;

            if (Number(code) !== 0 && !adapter.error)
                adapter.error = "PX HOSPITAL ROOMS EXIT " + String(code);
        }
    }

    Process {
        id: sessionsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                try {
                    const result = JSON.parse(body || "[]");

                    if (!Array.isArray(result))
                        throw new Error("PX Hospital sessions returned non-array data");

                    adapter.roomSessions = result;
                    adapter.sessionsError = "";

                    if (adapter.sessionLookupRoomId
                            === adapter.selectedConversationId) {
                        const matched = adapter.compatibleSession(result);
                        adapter.activeSessionId =
                            matched ? String(matched.id || "") : "";

                        if (adapter.activeSessionId)
                            adapter.sessionResolved(adapter.activeSessionId);
                    }
                } catch (parseError) {
                    adapter.sessionsError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL DOCTOR SESSIONS"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.sessionsError = adapter.compactPxError(
                        detail,
                        "HOSPITAL DOCTOR SESSIONS"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            const shouldContinue = adapter.continueAfterSessionDiscovery;
            adapter.sessionsLoading = false;
            adapter.continueAfterSessionDiscovery = false;

            if (Number(code) !== 0 && !adapter.sessionsError)
                adapter.sessionsError =
                    "PX HOSPITAL SESSIONS EXIT " + String(code);

            if (Number(code) === 0
                    && !adapter.sessionsError
                    && shouldContinue
                    && adapter.pendingTurnBody) {
                if (adapter.activeSessionId)
                    adapter.runPendingTurn();
                else
                    adapter.createSessionForPendingTurn();
            } else if (shouldContinue && adapter.sessionsError) {
                adapter.sending = false;
                adapter.sendError = adapter.sessionsError;
                adapter.pendingTurnBody = "";
                adapter.pendingTurnRoomId = "";
            }

            adapter.runQueuedSessionDiscovery();
        }
    }

    Process {
        id: sessionCreateProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    adapter.createdSessionResult = JSON.parse(body);
                } catch (parseError) {
                    adapter.sessionError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL DOCTOR SESSION CREATE"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.sessionError = adapter.compactPxError(
                        detail,
                        "HOSPITAL DOCTOR SESSION"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            adapter.creatingSession = false;

            if (Number(code) === 0
                    && !adapter.sessionError
                    && adapter.createdSessionResult) {
                adapter.activeSessionId =
                    String(adapter.createdSessionResult.id || "");

                if (!adapter.activeSessionId) {
                    adapter.sessionError =
                        "HOSPITAL DOCTOR SESSION CREATE // SESSION ID MISSING";
                } else {
                    adapter.sessionResolved(adapter.activeSessionId);
                    adapter.runPendingTurn();
                    return;
                }
            }

            adapter.sending = false;

            if (!adapter.sessionError)
                adapter.sessionError =
                    "PX HOSPITAL AGENT SESSION CREATE EXIT " + String(code);

            adapter.sendError = adapter.sessionError;
            adapter.pendingTurnBody = "";
            adapter.pendingTurnRoomId = "";
        }
    }

    Process {
        id: messagesProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                try {
                    const result = JSON.parse(body || "[]");

                    if (!Array.isArray(result))
                        throw new Error("PX Hospital messages returned non-array data");

                    adapter.messages = result;
                    adapter.messagesError = "";
                    adapter.messageReadResultAccepted = true;
                } catch (parseError) {
                    adapter.messagesError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL CONVERSATION MESSAGES"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.messagesError = adapter.compactPxError(
                        detail,
                        "HOSPITAL CONVERSATION MESSAGES"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            const completedRoom=adapter.messageReadRoomId;
            const accepted=adapter.messageReadResultAccepted&&adapter.messageReadEpoch===adapter.messageSelectionEpoch;
            adapter.messageReadRoomId="";
            adapter.messageReadEpoch=-1;
            adapter.messageReadResultAccepted=false;
            adapter.messagesLoading = false;

            if (Number(code) !== 0 && !adapter.messagesError)
                adapter.messagesError =
                    "PX HOSPITAL MESSAGES EXIT " + String(code);

            adapter.messageReceiptRoomId=Number(code)===0&&accepted&&!adapter.messagesError
                &&completedRoom!==""&&completedRoom===adapter.selectedConversationId&&!adapter.messageRefreshPending
                ? completedRoom:"";
            if (adapter.messageRefreshPending) {
                adapter.messageRefreshPending = false;
                adapter.refreshMessages();
            }
        }
    }

    Process {
        id: liveStreamProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    const result = JSON.parse(body);

                    if (!Array.isArray(result))
                        throw new Error("PX Hospital events returned non-array data");

                    if (adapter.sending
                            && adapter.liveStreamSessionId
                                === adapter.activeSessionId) {
                        adapter.rebuildLiveStream(result);
                        adapter.liveStreamError = "";
                    }
                } catch (parseError) {
                    adapter.liveStreamError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL DOCTOR STREAM"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();

                if (detail)
                    adapter.liveStreamError = adapter.compactPxError(
                        detail,
                        "HOSPITAL DOCTOR STREAM"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            adapter.liveStreamLoading = false;

            if (Number(code) !== 0 && !adapter.liveStreamError)
                adapter.liveStreamError =
                    "PX HOSPITAL EVENTS EXIT " + String(code);
        }
    }

    Timer {
        id: liveStreamTimer

        interval: 350
        repeat: true
        running:
            adapter.sending
            && adapter.activeSessionId.length > 0

        onRunningChanged: {
            if (running)
                Qt.callLater(adapter.refreshLiveStream);
        }

        onTriggered: adapter.refreshLiveStream()
    }

    Process {
        id: turnProcess

        stdinEnabled: true

        onStarted: {
            turnProcess.write(
                JSON.stringify({
                    prompt: adapter.turnBody
                }) + "\n"
            );
        }

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    adapter.lastTurnResult = JSON.parse(body);
                } catch (parseError) {
                    adapter.sendError = adapter.compactPxError(
                        body || parseError,
                        "HOSPITAL DOCTOR TURN"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();
                if (detail)
                    adapter.sendError = adapter.compactPxError(
                        detail,
                        "HOSPITAL DOCTOR TURN"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            adapter.sending = false;
            adapter.liveStreamLoading = false;

            if (Number(code) === 0
                    && !adapter.sendError
                    && adapter.lastTurnResult) {
                adapter.sendSuccessSerial += 1;
                adapter.messageSent();
                adapter.turnCompleted(adapter.lastTurnResult);
                adapter.pendingTurnBody = "";
                adapter.pendingTurnRoomId = "";
                adapter.turnBody = "";
                adapter.maybeRefreshSelectedRoom();
                adapter.discoverSession(
                    adapter.selectedConversationId,
                    false
                );
                return;
            }

            if (!adapter.sendError)
                adapter.sendError =
                    "PX HOSPITAL AGENT TURN EXIT " + String(code);

            adapter.pendingTurnBody = "";
            adapter.pendingTurnRoomId = "";
            adapter.turnBody = "";
            adapter.refreshMessages();
            adapter.discoverSession(
                adapter.selectedConversationId,
                false
            );
        }
    }

    Component.onCompleted: refresh()
}
