import QtQuick
import qs.components
import "../services/hospital"

Item {
    id: root

    property string roomId: ""
    property string repository: ""
    property string patientId: ""
    property string patientLabel: ""
    property string team: ""
    property string branch: ""
    property string bedPath: ""
    property string doctorId: ""
    property string providerId: ""
    property string assignmentId: ""

    // A default provider is not consent to overwrite the persisted Room choice.
    property string explicitProviderIdToPersist: ""
    readonly property string storedProviderId: {
        const rooms =
            Array.isArray(adapter.conversations)
            ? adapter.conversations : [];
        for (let i = 0; i < rooms.length; ++i) {
            const room = rooms[i] || {};
            if (String(room.id || "") === String(root.roomId || ""))
                return String(room.providerId || "").trim();
        }
        return "";
    }
    readonly property string effectiveProviderId:
        String(root.explicitProviderIdToPersist
            || root.storedProviderId
            || root.providerId || "").trim()

    readonly property string activeSessionId: adapter.activeSessionId

    readonly property var displayMessages: {
        const source =
            Array.isArray(adapter.messages)
            ? adapter.messages
            : [];
        const rows = source.slice();

        if (adapter.sending && adapter.liveStreamText) {
            rows.push({
                id:
                    "live-doctor-stream-"
                    + String(adapter.activeSessionId || ""),
                direction: "incoming",
                messageType: "provider_stream",
                transient: true,
                body: "LIVE // " + adapter.liveStreamText
            });
        }

        return rows;
    }

    signal closeRequested()
    signal richActionRequested(string action, string value, var message)

    readonly property var conversation: {
        const rows =
            Array.isArray(adapter.conversations)
            ? adapter.conversations
            : [];

        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i] || {};
            if (String(row.id || "") === String(root.roomId || ""))
                return row;
        }

        if (!root.roomId)
            return null;

        return {
            id: root.roomId,
            displayNameInProfile: root.roomId,
            nickname:
                root.effectiveProviderId
                ? root.effectiveProviderId.toUpperCase()
                : ""
        };
    }

    readonly property string statusText: {
        if (adapter.bindingRoom)
            return "BINDING";

        if (adapter.sending)
            return adapter.liveStreamText ? "STREAMING" : "SENDING";

        if (adapter.messagesLoading || adapter.loading)
            return "LOADING";

        if (adapter.bindError
                || adapter.sendError
                || adapter.messagesError
                || adapter.error)
            return "ERROR";

        if (adapter.creatingSession || adapter.sessionsLoading)
            return "CONNECTING";

        if (root.activeSessionId)
            return "CONNECTED";

        return root.effectiveProviderId ? "READY TO CONNECT" : "ROOM CHAT";
    }

    function roomBinding() {
        const binding = {
            id: root.roomId,
            repository: root.repository,
            patientId: root.patientId,
            patientLabel: root.patientLabel,
            team: root.team || root.roomId,
            branch: root.branch,
            bedPath: root.bedPath,
            doctorId: root.doctorId,
            assignmentId: root.assignmentId
        };
        // PX preserves stored provider when the explicit field is omitted.
        const explicitProvider =
            String(root.explicitProviderIdToPersist || "").trim();
        if (explicitProvider)
            binding.providerId = explicitProvider;
        return binding;
    }

    function syncRoomBinding() {
        if (!root.roomId) {
            adapter.selectedConversationId = "";
            adapter.messages = [];
            return;
        }

        if (root.repository) {
            adapter.bindRoom(root.roomBinding());
            return;
        }

        adapter.loadMessages(root.roomId);
    }

    function scheduleRoomBinding() {
        bindTimer.restart();
    }

    function refresh() {
        adapter.refresh();
        scheduleRoomBinding();
    }

    onRoomIdChanged: scheduleRoomBinding()
    onRepositoryChanged: scheduleRoomBinding()
    onPatientIdChanged: scheduleRoomBinding()
    onPatientLabelChanged: scheduleRoomBinding()
    onTeamChanged: scheduleRoomBinding()
    onBranchChanged: scheduleRoomBinding()
    onBedPathChanged: scheduleRoomBinding()
    onDoctorIdChanged: scheduleRoomBinding()
    onAssignmentIdChanged: scheduleRoomBinding()
    onExplicitProviderIdToPersistChanged: scheduleRoomBinding()

    HospitalChatActionService {
        id: chatActionService
        bedPath: root.bedPath
    }

    HospitalRoomConversationAdapter {
        id: adapter

        doctorId: root.doctorId
        providerId: root.effectiveProviderId
        workingDirectory: root.bedPath
    }

    Timer {
        id: bindTimer

        interval: 0
        repeat: false

        onTriggered: root.syncRoomBinding()
    }

    ConversationFeed {
        id: feed
        scrollbarHandleStyle: "star"

        anchors.fill: parent

        conversation: root.conversation
        messages: root.roomId ? root.displayMessages : []
        loading: adapter.messagesLoading
        error:
            adapter.bindError
            || adapter.sessionError
            || adapter.sessionsError
            || adapter.messagesError
            || (
                root.roomId
                ? ""
                : adapter.error
            )

        sending: adapter.sending
        sendError: adapter.sendError
        sendSuccessSerial: adapter.sendSuccessSerial

        messageTextFormat: Text.MarkdownText
        richMessageActions: true
        transcriptExportEnabled:!!root.roomId&&!!root.activeSessionId&&!adapter.bindingRoom
            &&adapter.selectedConversationId===root.roomId&&adapter.sessionLookupRoomId===root.roomId
            &&adapter.transcriptRowsCurrent
            &&!adapter.creatingSession&&!adapter.sessionsLoading&&!adapter.messagesLoading&&!adapter.sending
        emptyConversationLabel: "SELECT A ROOM"
        composerPlaceholder:
            root.doctorId
            ? "MESSAGE " + root.doctorId.toUpperCase() + "..."
            : "MESSAGE ROOM..."

        onSendRequested: function(conversationId, text) {
            adapter.sendMessage(conversationId, text);
        }

        onMessageActionRequested: function(action, message, value) {
            let resolvedAction = String(action || "").toUpperCase();
            let resolvedValue = String(value || "");

            if (resolvedAction === "LINK") {
                const routed = chatActionService.classifyLink(resolvedValue);
                resolvedAction = String(routed.action || "UNKNOWN");
                resolvedValue = String(routed.value || "");
            }

            if (chatActionService.handleLocal(
                    resolvedAction,
                    resolvedValue))
                return;

            root.richActionRequested(
                resolvedAction,
                resolvedValue,
                message
            );
        }

        onComposerEscapeRequested: root.closeRequested()
    }

    Component.onCompleted: refresh()
}
