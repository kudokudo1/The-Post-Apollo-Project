import QtQuick
import "../components"
import "ForestChatSessionPolicy.js" as SessionPolicy

// Forest's chat rail borrows Social's contact-list presentation recipe:
// a fixed heading, vertical ListView, row previews and the shared star scroll.
// Social ContactList is provider/contact-specific; Forest owns no contacts.
// Read-only until a trusted Forest session source supplies real sessions.
Rectangle {
    id: chatListRoot

    property var sessions: []
    property bool hostConnected: false
    // Compact status-only mount: history remains in its authorized surface.
    property bool statusOnly: false
    property bool inventoryObserved: true
    // These read-only signals come from B0; they do not establish a chat host.
    property string treeKey: ""
    // Public display label only; never a member ID or authority.
    property string treeName: ""
    property string inventoryStatus: "NOT_CHECKED"
    property int discoveredModels: 0
    property string selectedModel: ""
    property string searchText: ""
    property bool selectionEnabled: false
    // Display the owner's acknowledged selection; never select on click alone.
    property string selectedSessionId: ""
    // ForestW already supplies the left divider on its Tree pane.
    // Standalone mounts can request that exact divider here instead.
    property bool leftDivider: false
    property bool newChatShown: false
    property bool newChatAvailable: false
    property string newChatObjectName: "forestNewChat"
    signal newChatPressed()
    signal newChatRequested()
    property Component footerComponent: newChatShown ? sharedNewChat : null
    Component {
        id: sharedNewChat
        ActionButton {
            objectName: chatListRoot.newChatObjectName
            implicitHeight: 26
            label: "NEW CHAT"
            accentColor: Colors.green
            available: chatListRoot.newChatAvailable
            onPressStateChanged: pressed => { if (pressed) chatListRoot.newChatPressed(); }
            onLeftClicked: chatListRoot.newChatRequested()
        }
    }
    signal sessionRequested(string sessionId, double revision)
    readonly property var matchingSessions: searchText === "" ? visibleSessions : visibleSessions.filter(row=>row.title.toLowerCase().indexOf(searchText.toLowerCase())>=0)
    function requestSession(id,revision) {
        if(statusOnly||!enabled||!hostConnected||!selectionEnabled||!matchingSessions.some(row=>row.session_id===id&&row.revision===revision))return false;
        sessionRequested(id,revision);return true;
    }
    // The host must already authorize owner and Tree scope. This is only
    // a defensive presentation filter; it never authorizes SQLite access.
    readonly property var visibleSessions: hostConnected
        ? SessionPolicy.openSessions(sessions, treeKey) : []

    color: Colors.black
    border.width: 0
    clip: true
    enabled: width > 0 && visible
    Accessible.ignored: !enabled

    Rectangle {
        id: chatListHeader
        objectName: "forestChatRailHeader"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 55
        color: Colors.dark

        GohuText {
            anchors.left: parent.left
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.top: parent.top
            anchors.topMargin: 9
            font.pixelSize: 12
            color: Colors.cyan
            text: chatListRoot.treeName
            textFormat: Text.PlainText
            elide: Text.ElideRight
            Accessible.ignored: !chatListRoot.enabled
        }
        GohuText {
            anchors.left: parent.left
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            font.pixelSize: 9
            color: Colors.orange
            text: "COLONY UNAVAILABLE"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            Accessible.ignored: !chatListRoot.enabled
        }
        Rectangle {
            objectName: "forestChatRailHeaderDivider"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Colors.green
        }
    }

    // Show a REAL B0 model signal even while protected B1 session reads
    // remain unavailable. This status never means that a Tree is running.
    Rectangle {
        id: modelStatusStrip
        objectName: "forestChatRailInventory"
        anchors.top: chatListHeader.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 56
        color: Colors.black
        GohuText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 10
            anchors.rightMargin: 9
            anchors.topMargin: 8
            font.pixelSize: 9
            color: chatListRoot.inventoryStatus === "REACHABLE"
                   ? Colors.green : Colors.orange
            text: !chatListRoot.inventoryObserved ? "OLLAMA // UNKNOWN"
                : chatListRoot.inventoryStatus === "REACHABLE"
                ? "OLLAMA // " + chatListRoot.discoveredModels + " FOUND"
                : chatListRoot.inventoryStatus === "CHECKING"
                    ? "OLLAMA // SCANNING"
                    : chatListRoot.inventoryStatus === "NOT_CHECKED"
                        ? "OLLAMA // NOT SCANNED" : "OLLAMA // OFFLINE"
            elide: Text.ElideRight
            textFormat: Text.PlainText
            Accessible.ignored: !chatListRoot.enabled
        }
        GohuText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 9
            anchors.bottomMargin: 8
            font.pixelSize: 9
            color: Colors.cyan
            text: !chatListRoot.inventoryObserved ? "MODEL // UNKNOWN"
                : chatListRoot.selectedModel
                  ? "MODEL // " + chatListRoot.selectedModel
                  : "MODEL // NOT SELECTED"
            elide: Text.ElideRight
            textFormat: Text.PlainText
            Accessible.ignored: !chatListRoot.enabled
        }
    }

    ListView {
        id: activeChatList
        Accessible.ignored: !chatListRoot.enabled
        anchors.top: modelStatusStrip.bottom
        anchors.bottom: footerHost.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 19
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        clip: true
        spacing: 7
        model: !chatListRoot.statusOnly && chatListRoot.hostConnected ? chatListRoot.matchingSessions : []
        // Default Forest view remains read-only. Optional selection emits
        // only an intent to the authorized mounting host.
        delegate: Rectangle {
            required property var modelData
            width: activeChatList.width
            height: 65
            radius: 0
            color: modelData.session_id===chatListRoot.selectedSessionId ? Colors.yellow : Colors.dark
            border.width: 1
            border.color: Colors.cyan
            TapHandler {
                enabled:chatListRoot.selectionEnabled&&chatListRoot.hostConnected
                onTapped:chatListRoot.requestSession(modelData.session_id,modelData.revision)
            }

            GohuText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 9
                text: String(modelData.title || "")
                textFormat: Text.PlainText
                Accessible.ignored: !chatListRoot.enabled
                font.pixelSize: 12
                color: modelData.session_id===chatListRoot.selectedSessionId ? Colors.magenta : Colors.orange
                elide: Text.ElideRight
            }
            GohuText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 9
                text: "OPEN // REV " + String(modelData.revision)
                textFormat: Text.PlainText
                Accessible.ignored: !chatListRoot.enabled
                font.pixelSize: 10
                color: modelData.session_id===chatListRoot.selectedSessionId ? Colors.magenta : Colors.cyan
                elide: Text.ElideRight
            }
        }
    }

    NeonScrollBar {
        flickable: activeChatList
        Accessible.ignored: !chatListRoot.enabled || !visible
        handleStyle: "star"
        accountForContentOrigin: true
        visible: chatListRoot.hostConnected
                 && activeChatList.contentHeight > activeChatList.height
    }

    GohuText {
        anchors.centerIn: activeChatList
        width: Math.max(1, activeChatList.width - 8)
        // Connectivity and an empty projection do not prove complete coverage.
        text: chatListRoot.statusOnly ? "CONVERSATIONS // HISTORY"
            : chatListRoot.hostConnected
              ? (chatListRoot.visibleSessions.length===0 ? "CHAT COVERAGE UNKNOWN" : "NO MATCHING CONVERSATIONS")
              : "CHAT HOST OFFLINE"
        Accessible.ignored: !chatListRoot.enabled || !visible
        color: Colors.orange
        font.pixelSize: 10
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        visible: chatListRoot.statusOnly || !chatListRoot.hostConnected || chatListRoot.matchingSessions.length === 0
    }

    // Optional local action slot. The original heading and status strip
    // always stay flush with the top, as in ForestW.
    Loader {
        id: footerHost
        objectName: "forestChatRailFooter"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: active ? VisualLanguage.forestComposerBottomGap : 0
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        active: chatListRoot.footerComponent !== null
        sourceComponent: chatListRoot.footerComponent
        height: item ? item.implicitHeight : 0
    }
    Rectangle {
        objectName: "forestChatRailLeftDivider"
        visible: chatListRoot.leftDivider
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Colors.green
        z: 2
    }
    Rectangle {
        objectName: "forestChatRailRightDivider"
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Colors.green
        z: 2
    }
}
