import QtQuick
import "OpenPresentationPolicy.js" as OpenPresentation
import Quickshell
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

Rectangle {
    id: chatFeed

    // Private conversation content never joins the outer widget's automatic
    // reading scope. This feed owns local text selection and no draft handoff.
    property string documentSelectionRole: "owned"
    readonly property var transcriptSelection: privateReader
    DocumentSelectionScope {
        id: privateReader
        anchors.fill: chatFeed
        documentRoot: chatFeed
        visibleFragmentsOnly: true
        copyLoadedTranscript:chatFeed.transcriptExportReady?chatFeed.copyLoadedTranscript:null
        sessionEnabled: messageList.visible && (chatFeed.messageTextFormat === Text.PlainText || chatFeed.richReaderReady)
    }

    // Explicit local transcript action. No host is admitted by default.
    // The mounted owner must establish a stable current source. The shared
    // component neither fetches history nor guesses authors or settlement.
    property bool transcriptExportEnabled:false
    property bool transcriptSettledTail:false
    property bool transcriptUserAssistantRoles:false
    readonly property bool transcriptExportReady:validateTranscript()
    function exactTranscriptBody(row,index){
        return _streamingTailActive && index===messages.length-1 ? _streamingTailBody : row.body;
    }
    function validateTranscript(){
        if(!transcriptExportEnabled||!visible||discordMode||!conversation||!effectiveScope
                ||loading||sending||error!==""||!Array.isArray(messages)||!messages.length
                ||messages.length>4096||(_streamingTailActive&&!transcriptSettledTail))return false;
        let size=0;
        for(let i=0;i<messages.length;i++){
            const row=messages[i];
            if(!row||(row.direction!=="incoming"&&row.direction!=="outgoing")
                    ||typeof row.body!=="string"||row.transient||row.messageType==="provider_stream"
                    ||(row.ordinal!==undefined&&(!Number.isSafeInteger(row.ordinal)||row.ordinal<1)))return false;
            if(_streamingTailActive&&i===messages.length-1&&row.direction!=="incoming")return false;
            const body=exactTranscriptBody(row,i);
            if(typeof body!=="string")return false;
            size+=body.length;
            if(size>2097152)return false;
        }
        return true;
    }
    function copyLoadedTranscript(){
        // Recheck the actual owner and current model on the explicit click.
        // A context menu surviving a scope change cannot export stale rows.
        if(!validateTranscript())return false;
        const turns=messages.map((row,index)=>{
            const turn={index:index+1,direction:row.direction,body:exactTranscriptBody(row,index)};
            if(transcriptUserAssistantRoles)turn.role=row.direction==="outgoing"?"user":"assistant";
            if(row.ordinal!==undefined)turn.sourceOrdinal=row.ordinal;
            return turn;
        });
        const serialized=JSON.stringify({format:"post-apollo.loaded-transcript",version:1,
            coverage:"loaded-model-only",turns:turns},null,2);
        if(serialized.length>4194304)return false;
        transcriptClipboard.text=serialized;
        transcriptClipboard.selectAll();
        transcriptClipboard.copy();
        transcriptClipboard.clear();
        return true;
    }
    TextEdit {
        id:transcriptClipboard
        visible:false
        readOnly:true
        textFormat:TextEdit.PlainText
    }

    // Host semantic family: ordinary messaging bar; Hospital star.
    property string scrollbarHandleStyle: "bar"

    property var conversation: null
    property var messages: []
    property bool loading: false
    property string error: ""

    property bool sending: false
    property string sendError: ""
    property int sendSuccessSerial: 0
    property bool sendEnabled: true

    // Router-provided service + conversation identity. The default derives
    // a local scope for other ConversationFeed consumers (such as Hospital).
    property string scopeId: ""
    readonly property string effectiveScope: scopeId || (conversation ? "default:" + conversation.id : "")
    property string previousScope: ""
    property var draftByScope: ({})
    property var pendingByScope: ({})

    signal sendRequested(string conversationId, string text)
    signal messageActionRequested(string action, var message, string value)

    signal composerEscapeRequested

    property int pendingSendSerial: -1

    // Host-level presentation knobs keep this surface transport-agnostic.
    // Sessions keeps the plain-text defaults; Hospital can opt into
    // Markdown/richer rendering without forking the conversation shell.
    property int messageTextFormat: Text.PlainText
    readonly property bool richInlineMode:messageTextFormat===Text.MarkdownText||messageTextFormat===Text.RichText
    // Never skip a visible unsupported row while copying a cross-message
    // range. Complex Markdown keeps its original local COPY action instead.
    readonly property bool richReaderReady:{
        if(!richInlineMode)return false;
        const visible=privateReader.fragments.filter(f=>f&&f.source&&f.source.visible
            &&f.visibleRect().width>0&&f.visibleRect().height>0&&f.value.length>0);
        return visible.length>0&&visible.every(f=>f.richInlineSupported);
    }
    property string emptyConversationLabel: "SELECT A CONTACT"
    property string composerPlaceholder: "MESSAGE..."
    property string sendLabel: "SEND"
    property string sendingLabel: "SENDING"
    property bool richMessageActions: false

    // Independent, default-preserving presentation options for embedded feeds.
    // These are UI controls only, not a transport or authorization boundary.
    property bool showHeader: true
    property bool showComposer: true

    // Opt-in presentation only: the owner keeps a stable, last incoming
    // message row while publishing bounded whole-body snapshots. The owner
    // must independently fence source, original operation and view lifetime.
    // No transport, admission, terminal state or receipt is inferred here.
    property bool streamingTailEnabled: false
    readonly property bool streamingTailEligible: streamingTailEnabled
        && visible && !discordMode && !showComposer && !sendEnabled
        && !richMessageActions && messageTextFormat === Text.PlainText
        && !loading && error === "" && conversation !== null
        && effectiveScope !== "" && messages.length > 0
        && messages[messages.length - 1].direction === "incoming"
    property bool _streamingTailActive: false
    property string _streamingTailBody: ""

    function clearStreamingTail() {
        _streamingTailActive = false;
        _streamingTailBody = "";
    }

    // Replace display text without resetting the ListView model. Never use
    // this scope string as authority; it is only a local display correlation.
    // Owner must keep the baseline messages immutable for this lifetime.
    function updateStreamingTail(scope, body) {
        if (!streamingTailEligible || scope !== effectiveScope
                || typeof body !== "string" || !body || body.indexOf("\x00") !== -1)
            return false;
        try {
            if (encodeURIComponent(body).replace(/%[0-9a-fA-F]{2}|[^%]/g, "x").length > 16000)
                return false;
        } catch (_) {
            return false;
        }
        messageList.forceLayout();
        const follow = messageList.atYEnd && !messageList.moving;
        _streamingTailBody = body;
        _streamingTailActive = true;
        messageList.forceLayout();
        if (follow)
            messageList.positionViewAtEnd();
        return true;
    }

    onStreamingTailEligibleChanged: {
        if (!streamingTailEligible)
            clearStreamingTail();
    }
    onMessagesChanged: { privateReader.clear(); clearStreamingTail(); }
    onConversationChanged: { privateReader.clear(); clearStreamingTail(); }

    onShowComposerChanged: {
        if (!showComposer && messageInput)
            messageInput.focus = false;
    }

    function firstCodeBlock(value) {
        const text = String(value || "");
        const match = /\`\`\`[^\n]*\n([\s\S]*?)\`\`\`/.exec(text);
        return match ? String(match[1] || "").trim() : "";
    }

    function firstFileReference(value) {
        const text = String(value || "");
        const match = /(?:^|[\s\`(])((?:\.\.?\/|\/)?[A-Za-z0-9_.@+-]+(?:\/[A-Za-z0-9_.@+-]+)*\.(?:qml|js|mjs|ts|tsx|jsx|py|sh|bash|zsh|fish|md|json|jsonc|yaml|yml|toml|ini|conf|css|scss|html|c|cc|cpp|h|hpp|rs|go|java|kt|sql))(?=$|[\s\`):,;])/i.exec(text);
        return match ? String(match[1] || "") : "";
    }

    function actionModel(message) {
        if (!richMessageActions)
            return [];

        const body = String((message || {}).body || "");
        if (!body)
            return [];

        const out = [
            { label: "COPY", action: "COPY", value: body }
        ];
        const code = firstCodeBlock(body);
        const file = firstFileReference(body);

        if (code)
            out.push({ label: "COPY CODE", action: "COPY_CODE", value: code });

        if (file)
            out.push({ label: "OPEN FILE", action: "OPEN_FILE", value: file });

        if (String((message || {}).direction || "") !== "outgoing")
            out.push({ label: "OPEN DIFF", action: "OPEN_DIFF", value: "" });

        return out;
    }

    // External-app mode keeps this normal shell underneath the provider
    // window while hiding only chat/header/composer contents.
    property bool discordMode: false
    // The workspace owns the section borders in flat presentation.
    property bool flatPresentation: false

    // Root must stay transparent or it blocks the translucent background.
    color: "transparent"
    radius: 0

    // =========================================================
    // BASE CHAT BACKGROUND
    // =========================================================

    Rectangle {
        id: chatBackground

        anchors.fill: parent
        visible: !chatFeed.flatPresentation

        color: Colors.black

        opacity: 0.85

        radius: 0
        z: 0
    }

    // =========================================================
    // HEADER
    // =========================================================

    Rectangle {
        id: header
        objectName: "conversationHeader"

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }

        height: 60

        visible: chatFeed.showHeader && !chatFeed.discordMode

        color: Colors.dark
        radius: 0

        z: 4

        // =====================================================
        // CONTACT INFO
        // =====================================================

        Row {
            id: headerContact

            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                leftMargin: 18
            }

            spacing: 12

            // =================================================
            // DEFAULT CONTACT ICON
            // =================================================

            Rectangle {
                id: contactIcon

                width: 34
                height: 34

                visible: !chatFeed.discordMode && chatFeed.conversation !== null

                color: Colors.black

                radius: 0

                border.width: 1
                border.color: Colors.cyan

                layer.enabled: visible && Window.window !== null

                layer.effect: DropShadow {
                    color: Colors.cyan

                    opacity: 0.55

                    horizontalOffset: 0
                    verticalOffset: 0

                    radius: 12
                    samples: 15

                    transparentBorder: true
                }

                Text {
                    anchors.centerIn: parent

                    text: "ጸ"

                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: 21

                    color: Colors.cyan
                }
            }

            // =================================================
            // CONTACT NAME
            // =================================================

            Text {
                id: headerText

                anchors.verticalCenter: parent.verticalCenter

                text: chatFeed.conversation ? (chatFeed.conversation.displayNameInProfile || chatFeed.conversation.nickname || chatFeed.conversation.id) : "SELECT A CONTACT"

                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 18

                color: Colors.cyan

                layer.enabled: Window.window !== null

                layer.effect: DropShadow {
                    color: Colors.cyan

                    opacity: 0.65

                    horizontalOffset: 0
                    verticalOffset: 0

                    radius: 14
                    samples: 15

                    transparentBorder: true
                }
            }
        }

        // =====================================================
        // HEADER SEPARATOR
        // =====================================================

        Rectangle {
            id: headerLine

            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }

            height: 2

            color: Colors.cyan
            radius: 0
        }

        SafeDropShadow {
            anchors.fill: headerLine
            safeSource: headerLine
            horizontalOffset: 0
            verticalOffset: 0

            radius: 14
            samples: 15

            color: Colors.cyan
            opacity: 0.6

            transparentBorder: true
        }
    }

    // =========================================================
    // MESSAGE VIEWPORT
    // =========================================================

    Rectangle {
        id: messageViewport
        objectName: "conversationViewport"

        anchors {
            top: chatFeed.showHeader ? header.bottom : parent.top
            left: parent.left
            right: parent.right
            bottom: composer.visible ? composer.top : parent.bottom
        }

        visible: !chatFeed.discordMode

        // Important: do NOT make this Colors.black,
        // otherwise it hides the transparency behind it.
        color: "transparent"

        radius: 0
        z: 1
    }

    // =========================================================
    // MESSAGE FEED
    // =========================================================

    ListView {
        id: messageList
        objectName: "conversationMessages"

        anchors {
            fill: messageViewport

            topMargin: 18
            leftMargin: 16
            rightMargin: 16

            bottomMargin: chatFeed.showComposer && chatFeed.sendError !== "" ? 30 : 16
        }

        z: 2

        visible: !chatFeed.discordMode && chatFeed.conversation && chatFeed.messages.length > 0 && chatFeed.error === ""

        spacing: 10
        clip: true

        model: chatFeed.messages
        // Browser-like left drag owns plain message text. Wheel, rail and
        // touchscreen scroll remain available; unproved rich/linked text
        // retains the previous mouse pan instead of guessing markup.
        acceptedButtons: privateReader.active ? Qt.NoButton : Qt.LeftButton
        onContentYChanged: privateReader.geometryChanged()

        onCountChanged: {
            if (count > 0) {
                positionViewAtEnd();
            }
        }

        delegate: Item {
            id: messageDelegate

            required property var modelData
            required property int index

            readonly property string renderedBody: chatFeed.streamingTailEligible
                && chatFeed._streamingTailActive && index === messageList.count - 1
                && modelData.direction === "incoming"
                ? chatFeed._streamingTailBody : (modelData.body || "")

            width: messageList.width

            property bool outgoing: modelData.direction === "outgoing"
            property var richActions: chatFeed.actionModel(modelData)

            property real maxBubbleWidth: messageList.width * 0.72

            property real desiredWidth: Math.min(
                maxBubbleWidth,
                Math.max(
                    richActions.length > 0 ? 330 : 120,
                    messageMeasure.implicitWidth + 24
                )
            )

            height: messageBubble.height + 4

            Text {
                id: messageMeasure

                visible: false

                text: messageDelegate.renderedBody

                textFormat: chatFeed.messageTextFormat

                font.family: "GohuFont 11 Nerd Font Mono"

                font.pixelSize: 14
            }

            Rectangle {
                id: messageBubble

                width: messageDelegate.desiredWidth

                height:
                    messageText.implicitHeight
                    + 24
                    + (messageDelegate.richActions.length > 0 ? 30 : 0)

                anchors.right: messageDelegate.outgoing ? parent.right : undefined

                anchors.left: messageDelegate.outgoing ? undefined : parent.left

                color: Colors.dark
                radius: 0

                border.width: 1

                border.color: messageDelegate.outgoing ? Colors.orange : Colors.cyan

                RectangularShadow {
                    anchors.fill: parent

                    spread: 2

                    color: messageDelegate.outgoing ? Colors.orange : Colors.cyan

                    opacity: 0.18

                    z: -1
                }

                RectangularShadow {
                    anchors.fill: parent

                    spread: 7

                    color: messageDelegate.outgoing ? Colors.orange : Colors.cyan

                    opacity: 0.04

                    z: -2
                }

                Text {
                    id: messageText
                    objectName: "conversationMessageBody"

                    x: 12
                    y: 12

                    width: messageBubble.width - 24

                    text: messageDelegate.renderedBody

                    wrapMode: Text.Wrap
                    textFormat: chatFeed.messageTextFormat

                    font.family: "GohuFont 11 Nerd Font Mono"

                    font.pixelSize: 14

                    color: messageDelegate.outgoing ? Colors.orange : Colors.cyan
                    opacity:messageFragment.richPaintActive?0:1

                    DocumentSelectionFragment {
                        automatic: true
                        id:messageFragment
                        owner: chatFeed.messageTextFormat === Text.PlainText || chatFeed.richInlineMode ? privateReader : null
                        richInlineEnabled:chatFeed.richInlineMode
                        richProbe:richNativeProbe.item
                        source: messageText
                        sequence: messageDelegate.index
                        focusOnPlainTap: true
                        onRichLinkActivated:link=>chatFeed.messageActionRequested("LINK",messageDelegate.modelData,String(link||""))
                    }
                    // The existing document menu owns selected-text clicks.
                    // An unselected body (including unsupported block
                    // Markdown) can expose the same explicit transcript action.
                    TapHandler {
                        enabled:chatFeed.transcriptExportReady&&!messageFragment.selected
                        acceptedButtons:Qt.RightButton
                        acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
                        gesturePolicy:TapHandler.DragThreshold
                        onTapped:eventPoint=>privateReader.openMenu(messageText.mapToItem(privateReader,eventPoint.position.x,eventPoint.position.y))
                    }
                    onLinkActivated: function(link) {
                        // Admitted inline links are owned by the existing
                        // source hit-map plus the shared drag-threshold tap.
                        // Complex rich content keeps native link activation.
                        if(messageFragment.richInlineSupported&&privateReader.active)return;
                        chatFeed.messageActionRequested(
                            "LINK",
                            messageDelegate.modelData,
                            String(link || "")
                        );
                    }
                }

                Loader {
                    id:richNativeProbe
                    // Sibling so original Text can remain the real hit source while its
                    // paint is swapped only during a proved selection. Never intercepts.
                    parent:messageBubble
                    x:messageText?.x ?? 0
                    y:messageText?.y ?? 0
                    width:messageText?.width ?? 0
                    height:messageText?.height ?? 0
                    z:(messageText?.z ?? 0)+1
                    enabled:false
                    visible:messageText?.visible===true
                    active:chatFeed.richInlineMode && !!messageText && messageText.visible
                        && messageFragment.inlineCandidate(messageText.text,messageText.textFormat)
                    sourceComponent: Component {
                        Item {
                            readonly property alias editor: richEdit
                            readonly property string plain:{
                                const revision=richEdit.text;
                                const count=richEdit.length;
                                return richEdit.getText(0,count);
                            }
                            // Native rich Text reports the assigned width and lineCount
                            // 1 even for wrapping. Compare actual height + baseline and
                            // bound the document extent; never guess paragraph spacing.
                            readonly property bool proven: !!messageText && plain.length>0
                                && plain.length===richEdit.length && !/[\u2028\u2029\ufffc]/.test(plain)
                                && !messageText.truncated
                                && Math.abs(richEdit.contentHeight-messageText.contentHeight)<0.5
                                && Math.abs(richEdit.baselineOffset-messageText.baselineOffset)<0.5
                                && richEdit.contentWidth<=messageText.width+1
                            TextEdit {
                                id:richEdit
                                anchors.fill:parent
                                readOnly:true
                                persistentSelection:true
                                selectByMouse:false
                                activeFocusOnPress:false
                                activeFocusOnTab:false
                                cursorVisible:false
                                text:messageText.text
                                textFormat:messageText?.textFormat===Text.MarkdownText?TextEdit.MarkdownText:TextEdit.RichText
                                font:messageText.font
                                color:messageText.color
                                opacity:messageFragment.richPaintActive?1:0
                                selectionColor:Colors.magenta
                                selectedTextColor:Colors.black
                                horizontalAlignment:messageText.horizontalAlignment
                                verticalAlignment:messageText.verticalAlignment
                                wrapMode:messageText.wrapMode
                            }
                        }
                    }
                }
                Row {
                    id: richActionRow

                    visible: messageDelegate.richActions.length > 0
                    x: 12
                    y: messageText.y + messageText.implicitHeight + 7
                    height: visible ? 20 : 0
                    spacing: 6

                    Repeater {
                        model: messageDelegate.richActions

                        Rectangle {
                            id: richActionButton
                            required property var modelData
                            readonly property bool openKey:["OPEN_FILE","OPEN_DIFF"].includes(String(modelData.action||""))
                            Accessible.role: Accessible.Button
                            Accessible.name: String(modelData.label||"")

                            width: Math.max(
                                54,
                                richActionLabel.implicitWidth + (openKey?Math.ceil(OpenPresentation.minimumArtWidth(height-4))+4:14)
                            )
                            height: 18
                            color:
                                richActionMouse.pressed
                                ? Colors.magenta
                                : richActionMouse.containsMouse
                                ? Colors.yellow
                                : Colors.black
                            border.width: 1
                            border.color:
                                openKey?(richActionMouse.pressed?Colors.magenta:Colors.orange):messageDelegate.outgoing
                                ? Colors.orange
                                : Colors.cyan

                            Text {
                                id: richActionLabel
                                visible: !parent.openKey
                                anchors.centerIn: parent
                                text: String(parent.modelData.label || "")
                                font.family: "GohuFont 11 Nerd Font Mono"
                                font.pixelSize: 8
                                color:
                                    richActionMouse.pressed
                                    ? Colors.black
                                    : richActionMouse.containsMouse
                                    ? Colors.orange
                                    : messageDelegate.outgoing
                                    ? Colors.orange
                                    : Colors.cyan
                            }

                            Loader {
                                active:richActionButton.openKey;anchors.fill:parent
                                sourceComponent:OpenActionContent {
                                    caption:String(richActionButton.modelData.label||"")
                                    captionPixelSize:8
                                    captionColor:richActionMouse.pressed?Colors.black:Colors.orange
                                    artworkHovered:richActionMouse.containsMouse;artworkPressed:richActionMouse.pressed
                                    illuminate:!richActionMouse.pressed&&!richActionMouse.containsMouse
                                }
                            }

                            MouseArea {
                                id: richActionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                onClicked: chatFeed.messageActionRequested(
                                    String(parent.modelData.action || ""),
                                    messageDelegate.modelData,
                                    String(parent.modelData.value || "")
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================
    // EMPTY STATE
    // =========================================================

    Text {
        id: emptyText

        anchors.centerIn: messageViewport

        visible: !chatFeed.discordMode && !chatFeed.conversation && !chatFeed.loading

        z: 3

        text: chatFeed.emptyConversationLabel

        font.family: "GohuFont 11 Nerd Font Mono"

        font.pixelSize: 18

        color: Colors.cyan
    }

    SafeDropShadow {
        anchors.fill: emptyText

        safeSource: emptyText
        horizontalOffset: 0
        verticalOffset: 0

        radius: 14
        samples: 15

        color: Colors.cyan

        opacity: emptyText.visible ? 0.60 : 0.0

        transparentBorder: true
    }

    // =========================================================
    // LOADING STATE
    // =========================================================

    Text {
        id: loadingText
        objectName: "conversationLoadingText"

        anchors.centerIn: messageViewport
        // Center the whole icon + caption, not just the caption.
        anchors.horizontalCenterOffset: 13

        visible: !chatFeed.discordMode && chatFeed.conversation && chatFeed.loading && chatFeed.messages.length === 0 && chatFeed.error === ""

        z: 3

        text: "LOADING..."

        font.family: "GohuFont 11 Nerd Font Mono"

        font.pixelSize: 16

        color: Colors.orange
    }

    // Passive unknown-progress readout: the existing history owner supplies
    // loading, and the same placeholder disappears on settled data or error.
    // No percentage or successful receipt is inferred by the shared feed.
    LoadingOuroboros {
        objectName: "conversationLoadingArtwork"
        anchors.right: loadingText.left
        anchors.rightMargin: 6
        anchors.verticalCenter: loadingText.verticalCenter
        width: 20
        height: width
        z: 3
        ink: Colors.orange
        phase: loadingText.visible ? "running" : "idle"
        visible: loadingText.visible
    }

    SafeDropShadow {
        anchors.fill: loadingText

        safeSource: loadingText
        horizontalOffset: 0
        verticalOffset: 0

        radius: 14
        samples: 15

        color: Colors.orange

        opacity: loadingText.visible ? 0.70 : 0.0

        transparentBorder: true
    }

    // =========================================================
    // ERROR STATE
    // =========================================================

    Text {
        id: errorText
        objectName: "conversationErrorText"

        anchors.centerIn: messageViewport

        visible: !chatFeed.discordMode && chatFeed.error !== ""

        z: 3

        width: messageViewport.width - 80
        height: Math.min(implicitHeight, 96)

        text: chatFeed.error

        wrapMode: Text.Wrap
        maximumLineCount: 5
        elide: Text.ElideRight
        clip: true

        horizontalAlignment: Text.AlignHCenter

        font.family: "GohuFont 11 Nerd Font Mono"

        font.pixelSize: 14

        color: Colors.red
    }

    SafeDropShadow {
        anchors.fill: errorText

        safeSource: errorText
        horizontalOffset: 0
        verticalOffset: 0

        radius: 14
        samples: 15

        color: Colors.red

        opacity: errorText.visible ? 0.75 : 0.0

        transparentBorder: true
    }

    // =========================================================
    // COMPOSER
    // =========================================================

    Rectangle {
        id: composer
        objectName: "conversationComposer"

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom

            leftMargin: 16
            rightMargin: 16
            bottomMargin: 16
        }

        height: 54

        visible: chatFeed.showComposer && !chatFeed.discordMode && chatFeed.conversation !== null
        enabled: chatFeed.showComposer

        color: Colors.dark
        radius: 0

        border.width: 1

        border.color: messageInput.activeFocus ? Colors.orange : Colors.cyan

        z: 4

        RectangularShadow {
            anchors.fill: parent

            spread: 3

            color: messageInput.activeFocus ? Colors.orange : Colors.cyan

            opacity: messageInput.activeFocus ? 0.50 : 0.25

            z: -1
        }

        RectangularShadow {
            anchors.fill: parent

            spread: 10

            color: messageInput.activeFocus ? Colors.orange : Colors.cyan

            opacity: messageInput.activeFocus ? 0.09 : 0.05

            z: -2
        }

        TextInput {
            id: messageInput
            onActiveFocusChanged: if (activeFocus) privateReader.clear()
            objectName: "conversationInput"

            anchors {
                left: parent.left
                right: sendButton.left
                verticalCenter: parent.verticalCenter

                leftMargin: 14
                rightMargin: 12
            }

            height: 30

            verticalAlignment: TextInput.AlignVCenter

            clip: true

            enabled: chatFeed.showComposer && !chatFeed.sending && chatFeed.sendEnabled

            color: enabled ? Colors.white : Colors.cyan

            selectionColor: Colors.orange

            selectedTextColor: Colors.black

            font.family: "GohuFont 11 Nerd Font Mono"

            font.pixelSize: 14

            Keys.onReturnPressed: function (event) {
                chatFeed.trySend();
                event.accepted = true;
            }

            Keys.onEnterPressed: function (event) {
                chatFeed.trySend();
                event.accepted = true;
            }

            Keys.onEscapePressed: function (event) {
                chatFeed.composerEscapeRequested();

                event.accepted = true;
            }
        }

        Text {
            anchors {
                left: messageInput.left
                verticalCenter: messageInput.verticalCenter
            }

            visible: messageInput.text.length === 0 && !messageInput.activeFocus

            text: chatFeed.composerPlaceholder

            font.family: "GohuFont 11 Nerd Font Mono"

            font.pixelSize: 14

            color: Colors.cyan

            opacity: 0.55
        }

        Rectangle {
            id: sendButton

            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }

            width: 92

            radius: 0

            property bool canSend: chatFeed.showComposer && chatFeed.sendEnabled && !chatFeed.sending && messageInput.text.trim() !== ""

            property bool isHovered: sendMouse.containsMouse && canSend

            property bool isPressed: sendMouse.pressed && canSend

            color: isPressed ? Colors.magenta : isHovered ? Colors.yellow : Colors.dark

            Rectangle {
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }

                width: 1

                color: sendButton.isPressed ? Colors.magenta : sendButton.isHovered ? Colors.orange : sendButton.canSend ? Colors.orange : Colors.cyan
            }

            Text {
                id: sendText

                anchors.centerIn: parent

                text: chatFeed.sending ? chatFeed.sendingLabel : chatFeed.sendLabel

                font.family: "GohuFont 11 Nerd Font Mono"

                font.pixelSize: 14

                color: sendButton.isPressed ? Colors.black : sendButton.isHovered ? Colors.orange : sendButton.canSend ? Colors.orange : Colors.cyan
            }

            SafeDropShadow {
                anchors.fill: sendText

                safeSource: sendText
                horizontalOffset: 0
                verticalOffset: 0

                radius: 14
                samples: 15

                color: sendButton.isPressed ? Colors.magenta : sendButton.isHovered ? Colors.orange : sendButton.canSend ? Colors.orange : Colors.cyan

                opacity: sendButton.isPressed ? 1.0 : sendButton.isHovered ? 0.8 : sendButton.canSend ? 0.6 : 0.25

                transparentBorder: true
            }

            RectangularShadow {
                anchors.fill: parent

                spread: 3

                color: sendButton.isPressed ? Colors.magenta : sendButton.isHovered ? Colors.orange : sendButton.canSend ? Colors.orange : Colors.cyan

                opacity: sendButton.isPressed ? 0.60 : sendButton.isHovered ? 0.50 : sendButton.canSend ? 0.30 : 0.12

                z: -1
            }

            RectangularShadow {
                anchors.fill: parent

                spread: 10

                color: sendButton.isPressed ? Colors.magenta : sendButton.isHovered ? Colors.orange : sendButton.canSend ? Colors.orange : Colors.cyan

                opacity: sendButton.isPressed ? 0.12 : sendButton.isHovered ? 0.09 : sendButton.canSend ? 0.06 : 0.03

                z: -2
            }

            MouseArea {
                id: sendMouse

                anchors.fill: parent

                hoverEnabled: true

                enabled: sendButton.canSend

                onClicked: {
                    chatFeed.trySend();
                }
            }
        }
    }

    // =========================================================
    // SEND ERROR
    // =========================================================

    Text {
        id: sendErrorText
        objectName: "conversationSendError"

        anchors {
            left: parent.left
            right: parent.right
            bottom: composer.top

            leftMargin: 20
            rightMargin: 20
            bottomMargin: 6
        }

        visible: chatFeed.showComposer && !chatFeed.discordMode && chatFeed.sendError !== ""

        z: 5

        text: chatFeed.sendError

        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        clip: true

        horizontalAlignment: Text.AlignHCenter

        font.family: "GohuFont 11 Nerd Font Mono"

        font.pixelSize: 12

        color: Colors.red
    }

    SafeDropShadow {
        anchors.fill: sendErrorText

        safeSource: sendErrorText
        horizontalOffset: 0
        verticalOffset: 0

        radius: 14
        samples: 15

        color: Colors.red

        opacity: sendErrorText.visible ? 0.75 : 0.0

        transparentBorder: true
    }

    // =========================================================
    // FULL CHAT BORDER
    // =========================================================

    Rectangle {
        id: chatFrame
        objectName: "conversationOuterFrame"

        anchors.fill: parent

        color: "transparent"

        radius: 0

        border.width: 1
        border.color: Colors.cyan

        visible: !chatFeed.flatPresentation

        z: 20
    }

    // =========================================================
    // SEND LOGIC
    // =========================================================

    // Preserve separate drafts. A late acknowledgement from a previous
    // provider/thread is never allowed to erase the text being composed now.
    onEffectiveScopeChanged: {
        privateReader.clear();
        clearStreamingTail();
        if (previousScope !== "")
            draftByScope[previousScope] = messageInput.text;
        previousScope = effectiveScope;
        messageInput.text = effectiveScope ? String(draftByScope[effectiveScope] || "") : "";
        finishConfirmedSend();
    }

    function finishConfirmedSend() {
        if (!effectiveScope)
            return;
        const pending = pendingByScope[effectiveScope];
        if (!pending || sendSuccessSerial <= pending.serial)
            return;
        if (messageInput.text.trim() === pending.text) {
            messageInput.clear();
            draftByScope[effectiveScope] = "";
        }
        delete pendingByScope[effectiveScope];
        if (showComposer)
            messageInput.forceActiveFocus();
        Qt.callLater(function () {
            if (messageList.count > 0 && effectiveScope !== "")
                messageList.positionViewAtEnd();
        });
    }

    function trySend() {
        if (!showComposer || !conversation || !sendEnabled || sending || !effectiveScope)
            return;

        const text = messageInput.text.trim();
        if (text === "")
            return;

        pendingByScope[effectiveScope] = { serial: sendSuccessSerial, text: text };
        sendRequested(conversation.id, text);
    }

    onSendSuccessSerialChanged: finishConfirmedSend()

    function focusMessageInput() {
        if (!showComposer || !conversation)
            return;

        Qt.callLater(function () {
            if (chatFeed.showComposer)
                messageInput.forceActiveFocus();
        });
    }

    NeonScrollBar {
        flickable: messageList
        handleStyle: chatFeed.scrollbarHandleStyle
        visible: messageList.visible && scrollable
    }
}
