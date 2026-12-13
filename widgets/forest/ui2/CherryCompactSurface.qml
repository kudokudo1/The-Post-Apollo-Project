import QtQuick
import QtQuick.Layouts
import "../../../components" as Shared

// Held presentation candidate. The mounting owner must authenticate each
// gesture, resolve attachments and provide actual audio/transport custody.
// Changing surface never sends, plays, captures or ends a conversation.
Item {
    id: root
    readonly property var surfaces: ["CHAT","VOICE","HISTORY","SETTINGS"]
    property string surface: "CHAT"
    property string chatDraft: ""
    property string voiceDraft: ""
    property double chatRevision: 0
    property double voiceRevision: 0
    property alias conversationClient: conversation
    property bool inputReady: false
    property var viewLease: null
    property var allowedActions: []
    signal gestureRequested(var lease, string surface, string action, string text, double revision)
    signal surfaceRequested(string surface)
    function selectSurface(next) {
        if(surfaces.indexOf(next)<0 || next===surface)return false;
        surface=next;surfaceRequested(next);return true;
    }
    function edit(text) {
        if(surface==="CHAT"){chatDraft=text;chatRevision++;}
        else if(surface==="VOICE"){voiceDraft=text;voiceRevision++;}
    }
    function request(action, capturedLease, capturedSurface) {
        if(!inputReady || !viewLease || capturedLease!==viewLease || capturedSurface!==surface
                || allowedActions.indexOf(action)<0)return false;
        const common=["MIC","STOP_AUDIO","ATTACH"];
        const permitted=surface==="CHAT"?common.concat(["SEND","TALK","STOP_REPLY","SPEAK_REPLY"])
            :surface==="VOICE"?common.concat(["READ","COPY"]):[];
        if(permitted.indexOf(action)<0)return false;
        gestureRequested(capturedLease,surface,action,surface==="CHAT"?chatDraft:voiceDraft,
            surface==="CHAT"?chatRevision:voiceRevision);
        return true;
    }
    RowLayout {
        anchors.fill:parent
        spacing:8
        ColumnLayout {
            Layout.preferredWidth:96
            Layout.alignment:Qt.AlignTop
            Repeater {
                model:root.surfaces
                Shared.ActionButton {
                    required property string modelData
                    Layout.fillWidth:true
                    Layout.preferredHeight:34
                    label:modelData
                    accentColor:root.surface===modelData?Shared.Colors.magenta:Shared.Colors.cyan
                    onLeftClicked:root.selectSurface(modelData)
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth:true
            Layout.fillHeight:true
            Shared.GohuText {
                Layout.fillWidth:true
                text:"CHERRY // "+root.surface
                color:Shared.Colors.magenta
                font.pixelSize:16
            }
            SharedConversationClient {
                id:conversation
                Layout.fillWidth:true
                Layout.fillHeight:true
                visible:root.surface==="CHAT"
            }
            Shared.GohuText {
                Layout.fillWidth:true
                Layout.fillHeight:true
                visible:root.surface!=="CHAT"
                text:root.surface==="VOICE"?"SUPPLIED TEXT // NO CONVERSATIONAL INFERENCE"
                    :root.surface==="HISTORY"?"SHARED HISTORY // HELD":"PREFERENCES // HELD"
                color:Shared.Colors.cyan
                wrapMode:Text.WordWrap
            }
            Rectangle {
                Layout.fillWidth:true
                Layout.preferredHeight:root.surface==="VOICE"?120:64
                visible:root.surface==="CHAT"||root.surface==="VOICE"
                color:Shared.Colors.black
                border.color:Shared.Colors.cyan
                TextEdit {
                    id:editor
                    anchors.fill:parent
                    anchors.margins:6
                    color:Shared.Colors.white
                    wrapMode:TextEdit.Wrap
                    text:root.surface==="CHAT"?root.chatDraft:root.voiceDraft
                    onTextChanged: {
                        if(root.surface==="CHAT" && text!==root.chatDraft)root.edit(text);
                        else if(root.surface==="VOICE" && text!==root.voiceDraft)root.edit(text);
                    }
                }
            }
            Flow {
                Layout.fillWidth:true
                visible:root.surface==="CHAT"||root.surface==="VOICE"
                spacing:4
                Repeater {
                    model:root.surface==="CHAT"?["ATTACH","MIC","TALK","SPEAK_REPLY","STOP_AUDIO","STOP_REPLY","SEND"]
                        :root.surface==="VOICE"?["ATTACH","MIC","READ","STOP_AUDIO","COPY"]:[]
                    Shared.ActionButton {
                        required property string modelData
                        property var capturedLease:null
                        property string capturedSurface:""
                        width:90
                        height:32
                        label:modelData
                        accentColor:Shared.Colors.cyan
                        available:root.inputReady&&!!root.viewLease&&root.allowedActions.indexOf(modelData)>=0
                        onPressStateChanged:pressed=>{
                            if(pressed){capturedLease=root.viewLease;capturedSurface=root.surface;}
                        }
                        onLeftClicked:root.request(modelData,capturedLease,capturedSurface)
                    }
                }
            }
        }
    }
}
