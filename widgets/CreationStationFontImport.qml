import QtQuick
import "../components"

SectionFrame {
    id:panel
    objectName:"creationStationFontImportPanel"
    required property var draft
    property bool picking:false
    inset:4;fillColor:Colors.black;fillOpacity:.45
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    function chooseFont(){
        if(picking||draft.importedLoading)return;
        picking=true;draft.importedStatus="SELECT ONE LOCAL FONT";
    }
    function settle(code,payload){
        if(!picking)return;
        picking=false;
        if(code===1){draft.importedStatus="SELECTION CANCELLED";return;}
        if(code!==0){draft.importedStatus=code===65?"INVALID FONT":code===70?"GTK DISPLAY UNAVAILABLE":code===71?"GTK PICKER UNAVAILABLE":"PICKER UNAVAILABLE";return;}
        try {
            const receipt=JSON.parse(payload);
            if(!draft.validFontReceipt(receipt)){draft.importedStatus="INVALID FONT RECEIPT";return;}
            draft.acceptFontReceipt(payload);
        } catch(_){draft.importedStatus="INVALID FONT RECEIPT";}
    }
    Loader {
        id:picker;active:panel.picking;source:"CreationStationFontReader.qml"
        onStatusChanged:if(status===Loader.Error && panel.picking)Qt.callLater(()=>panel.settle(69,""))
    }
    Connections {target:picker.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){Qt.callLater(()=>panel.settle(code,payload))}
    }
    GohuText {
        id:title;text:"FONT // IMPORT";color:Colors.white;font.pixelSize:9
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:12
    }
    GohuText {
        anchors.top:title.bottom;anchors.topMargin:3;anchors.bottom:notice.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right
        text:panel.draft.importedCandidate
            ?panel.draft.importedCandidate.aliases[0]+"\n"+panel.draft.importedCandidate.format+" // "+Math.ceil(panel.draft.importedCandidate.size/1024)+" KB\nLOCAL PREVIEW ONLY"
            :"TTF / OTF ≤ 2 MB\nPROCESS-LOCAL PREVIEW\nNO INSTALL / SAVE"
        textFormat:Text.PlainText;wrapMode:Text.WordWrap;clip:true
        color:Colors.cyan;font.pixelSize:9;verticalAlignment:Text.AlignVCenter
        horizontalAlignment:Text.AlignHCenter
    }
    GohuText {
        id:notice;objectName:"creationStationFontImportNotice"
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:buttons.top
        anchors.bottomMargin:2;height:12;text:panel.draft.importedStatus
        color:Colors.cyan;font.pixelSize:8;elide:Text.ElideRight;textFormat:Text.PlainText
    }
    Row {
        id:buttons;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:23;spacing:3
        ModeButton {
            objectName:"creationStationFontImport"
            width:(buttons.width-buttons.spacing)/2;height:parent.height;textOnly:true
            bordered:false;labelFontSize:8;labelText:"IMPORT";enabled:!panel.picking&&!panel.draft.importedLoading
            Accessible.name:"Choose a local font file"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:panel.chooseFont();Keys.onReturnPressed:panel.chooseFont();Keys.onSpacePressed:panel.chooseFont()
        }
        ModeButton {
            objectName:"creationStationFontImportPreview"
            width:(buttons.width-buttons.spacing)/2;height:parent.height;textOnly:true
            bordered:false;labelFontSize:8;labelText:"PREVIEW"
            enabled:!!panel.draft.importedCandidate&&!panel.picking&&!panel.draft.importedLoading
            selected:panel.draft.importedActive
            Accessible.name:"Temporarily preview font inside this process; no install"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:panel.draft.previewImportedFont()
            Keys.onReturnPressed:panel.draft.previewImportedFont();Keys.onSpacePressed:panel.draft.previewImportedFont()
        }
    }
}
