import QtQuick

// Presentation/intent only. The authenticated Phone owner must independently
// authenticate, bind recipient/profile/line, reserve original, and dispatch.
// No host is supplied by the Personal read pilot.
QtObject {
    id: view
    property var host: null
    property string contextKey: ""
    property string conversationId: ""
    property bool readVisible: false
    property string pendingId: ""
    property string pendingScope: ""
    property string pendingContext: ""
    property string pendingConversation: ""
    property bool unknownHold: false
    property bool sending: pendingId !== "" && !unknownHold
    property var successByScope: ({})
    property string feedback: ""
    property Timer deadline: Timer {
        interval: 70000
        repeat: false
        running: view.sending
        onTriggered: view.unknownHold = true
    }
    readonly property string scope: contextKey && conversationId ? contextKey + ":" + conversationId : ""
    readonly property int successSerial: Number(successByScope[scope] || 0)
    // A real owner notifies on any grant generation/authorization change.
    // A stale binding cannot confer authority; host also rechecks each request.
    readonly property int authorityRevision: host && typeof host.replyAuthorityRevision === "number"
        ? host.replyAuthorityRevision : -1
    readonly property bool canSend: readVisible && !!host && !!scope
        && authorityRevision >= 0 && !sending && !unknownHold && typeof host.canReply === "function" && host.canReply(contextKey, conversationId) === true
    // Send status belongs to a selected, already-authorized read thread.
    // Do not label disconnected/empty/loading PHONE as reply-locked.
    readonly property string status: !readVisible || !scope ? ""
        : unknownHold ? "OUTCOME UNKNOWN // DO NOT RESEND"
        : sending ? "SENDING // AWAITING PHONE"
        : feedback || (!host ? "READ ONLY // SEND ACCESS NOT GRANTED" : "")

    function requestReply(conversation, body) {
        if (!canSend || conversation !== conversationId || typeof body !== "string"
                || !body.trim() || body.length > 4096)
            return false;
        // Owner allocates one original-operation ID without sending. An exact
        // correlation is recorded here BEFORE dispatch (including sync receipt).
        let id;
        try {
            id = host.reserveReply(contextKey, conversation, body);
        } catch (_) {
            unknownHold = true;
            return false;
        }
        if (typeof id !== "string" || !/^[A-Za-z0-9_-]{16,96}$/.test(id)) {
            feedback = "REPLY REFUSED // NO APPROVED ORIGINAL";
            return false;
        }
        pendingId = id;
        pendingScope = scope;
        pendingContext = contextKey;
        pendingConversation = conversation;
        feedback = "";
        try {
            host.dispatchReply(id);
        } catch (_) {
            unknownHold = true;
        }
        return true;
    }

    // Host must publish authenticated original-operation result, not read
    // snapshot refresh or a generic provider success event.
    function acceptResult(id, context, conversation, state) {
        if (pendingId === "" || id !== pendingId || context !== pendingContext
                || conversation !== pendingConversation || unknownHold)
            return false;
        if (state === "PROVIDER_ACCEPTED") {
            const next = Object.assign({}, successByScope);
            next[pendingScope] = Number(next[pendingScope] || 0) + 1;
            successByScope = next;
            feedback = "PHONE ACCEPTED // DELIVERY NOT VERIFIED";
        } else if (state === "REFUSED_BEFORE_DISPATCH") {
            feedback = "REPLY NOT SENT";
        } else {
            unknownHold = true;
            return false;
        }
        pendingId = "";
        pendingScope = "";
        pendingContext = "";
        pendingConversation = "";
        return true;
    }

    onHostChanged: {
        if (pendingId !== "")
            unknownHold = true;
    }
}
