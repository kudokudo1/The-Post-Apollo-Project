import QtQuick
import QtQuick.Layouts
import "../../../components" as Shared

// Reusable presentation only. Each host mounts its own menu and provides
// its existing voice/preference controller. Opening never starts audio.
Rectangle {
    id: root
    property var controller:null
    property double menuEpoch:0
    onVisibleChanged:menuEpoch++
    onControllerChanged:menuEpoch++
    signal closeRequested()
    color:Shared.Colors.black
    border.width:1
    border.color:Shared.Colors.magenta
    clip:true
    Item {
        id:header
        anchors.top:parent.top
        anchors.left:parent.left
        anchors.right:parent.right
        height:33
        Shared.GohuText {
            anchors.left:parent.left
            anchors.leftMargin:9
            anchors.verticalCenter:parent.verticalCenter
            text:"FOREST // VOICES"
            color:Shared.Colors.magenta
            font.pixelSize:12
        }
        Shared.CrossCloseButton {
            anchors.right:parent.right
            anchors.rightMargin:6
            anchors.verticalCenter:parent.verticalCenter
            width:24
            Accessible.name:"Close voice menu"
            onCloseRequested:root.closeRequested()
        }
    }
    Flickable {
        id:viewport
        anchors.top:header.bottom
        anchors.bottom:parent.bottom
        anchors.left:parent.left
        anchors.right:parent.right
        anchors.margins:7
        clip:true
        contentWidth:width
        contentHeight:body.implicitHeight
        boundsBehavior:Flickable.StopAtBounds
        ColumnLayout {
            id:body
            width:viewport.width
            spacing:5
            Shared.GohuText {
                Layout.fillWidth:true
                text:!root.controller||!root.controller.voiceEngineKnown?"VOICE OWNER OFFLINE"
                    :root.controller.voiceEngineReady?"VOICE ENGINES // LOCAL":"VOICE ENGINE LOCKED"
                color:Shared.Colors.cyan
                wrapMode:Text.WordWrap
            }
            Repeater {
                model:[{engine:"kokoro",label:"HEART // KOKORO"},{engine:"piper",label:"FORTUNE // PIPER"},{engine:"espeak",label:"ESPEAK NG"}]
                Shared.ActionButton {
                    required property var modelData
                    objectName:({kokoro:"cherryVoiceEngineKokoro",piper:"cherryVoiceEnginePiper",espeak:"cherryVoiceEngineEspeak"})[modelData.engine]
                    Layout.fillWidth:true
                    Layout.preferredHeight:32
                    label:modelData.label
                    accentColor:Shared.Colors.cyan
                    selected:!!root.controller&&root.controller.voiceEngineKnown
                        &&root.controller.voiceEngineObservation.engine===modelData.engine
                    available:root.visible&&!!root.controller&&root.controller.voiceEngineReady&&!selected
                    property var captured:null
                    property double capturedEpoch:-1
                    acceptedButtons:Qt.LeftButton
                    onPressStateChanged:p=>{
                        if(p){captured=available?root.controller.captureVoiceEngine():null;capturedEpoch=root.menuEpoch;}
                    }
                    onLeftClicked:{
                        const c=captured;captured=null;
                        if(available&&capturedEpoch===root.menuEpoch&&c)
                            root.controller.requestVoiceEngine(c,modelData.engine);
                    }
                }
            }
            Shared.ActionButton {
                objectName:"cherrySpokenRepliesToggle"
                Layout.fillWidth:true
                Layout.preferredHeight:32
                label:"SPOKEN REPLIES // "+(!root.controller||!root.controller.ready?"HELD":root.controller.spokenReplies?"ON":"OFF")
                accentColor:Shared.Colors.magenta
                available:root.visible&&!!root.controller&&root.controller.ready
                    &&root.controller.allowedActions.indexOf("SPOKEN_REPLIES")>=0
                property var captured:null
                property double capturedEpoch:-1
                acceptedButtons:Qt.LeftButton
                onPressStateChanged:p=>{
                    if(p){captured=available?root.controller.capture():null;capturedEpoch=root.menuEpoch;}
                }
                onLeftClicked:{
                    const c=captured;captured=null;
                    if(available&&capturedEpoch===root.menuEpoch&&c)
                        root.controller.request(c,"SPOKEN_REPLIES",!root.controller.spokenReplies);
                }
            }
            Shared.GohuText {
                Layout.fillWidth:true
                text:"ENGINE // CURRENT SESSION\nSAVE SHARED PREFERENCES IN MODELS"
                color:Shared.Colors.cyan
                wrapMode:Text.WordWrap
            }
        }
    }
}
