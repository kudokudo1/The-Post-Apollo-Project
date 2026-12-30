import QtQuick

// Presentation only: the mounting owner supplies the conversation identity,
// status and rows. The actual ConversationFeed remains accessible to it.
Item {
    id: panel
    property alias feed: localFeed
    property alias flatPresentation: localFeed.flatPresentation
    property alias conversation: localFeed.conversation
    property alias transcriptExportEnabled:localFeed.transcriptExportEnabled
    property alias transcriptSettledTail:localFeed.transcriptSettledTail
    property alias scopeId: localFeed.scopeId
    property alias emptyConversationLabel: localFeed.emptyConversationLabel
    property alias feedObjectName: localFeed.objectName
    property alias statusObjectName: localStatus.objectName
    property string statusText: ""
    property bool statusVisible: false
    property color statusColor: Colors.orange
    property bool wrapStatus: false
    GohuText {
        id: localStatus
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        visible: panel.statusVisible
        height: visible ? (panel.wrapStatus ? Math.max(20, implicitHeight) : 20) : 0
        text: panel.statusText
        textFormat: Text.PlainText
        font.pixelSize: 10
        color: panel.statusColor
        elide: panel.wrapStatus ? Text.ElideNone : Text.ElideRight
        wrapMode: panel.wrapStatus ? Text.WordWrap : Text.NoWrap
    }
    ConversationFeed {
        id: localFeed
        anchors.top: localStatus.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        showHeader: false
        showComposer: false
        sendEnabled: false
        richMessageActions: false
        messageTextFormat: Text.PlainText
        transcriptUserAssistantRoles:true
        streamingTailEnabled: true
    }
}
