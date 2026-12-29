import QtQuick
import "../components"

SectionFrame {
    id: panel
    objectName: "creationStationPicturePalette"
    required property var draft
    property var candidate: null
    property string notice: "LOCAL PICTURE // CHOOSE"
    property bool picking: false
    readonly property bool canGenerate: !!candidate && !picking && !draft.draftDirty
    inset: 4; fillColor: Colors.black; fillOpacity: .45
    borderColor: Colors.white; borderOpacity: .35; borderWidth: 1

    function choosePicture() {
        if (picking) return;
        notice="SELECT A LOCAL IMAGE";
        picking=true;
    }
    function settle(code, payload) {
        if (!picking) return;
        picking=false;
        if (code===1) { notice=candidate?"PICTURE READY":"SELECTION CANCELLED"; return; }
        if (code!==0) {
            candidate=null;
            notice=code===65?"INVALID PICTURE":code===78?"PILLOW UNAVAILABLE":"PICKER UNAVAILABLE";
            return;
        }
        try {
            const reply=JSON.parse(payload);
            if (reply.version!==1 || !draft.validPictureCandidate(reply.preview)
                    || typeof reply.thumbnail!=="string" || reply.thumbnail.length>50000
                    || !/^[A-Za-z0-9+/]+={0,2}$/.test(reply.thumbnail)) {
                candidate=null; notice="INVALID PICTURE RECEIPT"; return;
            }
            candidate=reply;
            notice=reply.preview.source.format+" // "+reply.preview.source.width+" × "+reply.preview.source.height;
        } catch (_) { candidate=null; notice="INVALID PICTURE RECEIPT"; }
    }
    Loader {
        id: picker
        active: panel.picking
        source: "CreationStationPictureReader.qml"
        onStatusChanged: if (status===Loader.Error && panel.picking) panel.settle(69,"")
    }
    Connections {
        target: picker.item
        function onCompleted(code,payload) { Qt.callLater(()=>panel.settle(code,payload)); }
    }
    GohuText {
        id: title
        text:"PICTURE // PALETTE"; color:Colors.white;font.pixelSize:9
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:12
        elide:Text.ElideRight
    }
    Item {
        anchors.top:title.bottom;anchors.topMargin:3
        anchors.bottom:noticeText.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right
        Image {
            objectName:"creationStationPictureThumbnail"
            anchors.fill:parent;fillMode:Image.PreserveAspectFit;smooth:true
            source:panel.candidate?"data:image/png;base64,"+panel.candidate.thumbnail:""
        }
        GohuText {
            anchors.centerIn:parent
            visible:!panel.candidate;text:"PNG / JPEG / WEBP"
            color:Colors.cyan;font.pixelSize:8
        }
    }
    GohuText {
        id:noticeText
        objectName:"creationStationPictureNotice"
        anchors.left:parent.left;anchors.right:parent.right
        anchors.bottom:buttons.top;anchors.bottomMargin:2;height:12
        text:panel.draft.draftDirty?"UNSAVED DRAFT // KEEP":panel.notice
        color:panel.draft.draftDirty?Colors.orange:Colors.cyan
        font.pixelSize:8;elide:Text.ElideRight
    }
    Row {
        id:buttons
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:23;spacing:3
        ModeButton {
            objectName:"creationStationPictureImport"
            width:(buttons.width-buttons.spacing)/2;height:parent.height
            textOnly:true;bordered:false;labelFontSize:8;labelText:"IMPORT"
            enabled:!panel.picking
            Accessible.name:"Choose one local picture"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            Keys.onReturnPressed:panel.choosePicture()
            Keys.onSpacePressed:panel.choosePicture()
            onTriggered:panel.choosePicture()
        }
        ModeButton {
            objectName:"creationStationPictureGenerate"
            width:(buttons.width-buttons.spacing)/2;height:parent.height
            textOnly:true;bordered:false;labelFontSize:8;labelText:"GENERATE"
            enabled:panel.canGenerate
            Accessible.name:"Create an unsaved source swatch draft"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            function generate() {
                if (panel.canGenerate && panel.draft.importPictureCandidate(panel.candidate.preview))
                    panel.notice="SOURCE SWATCHES // DRAFT";
            }
            Keys.onReturnPressed:generate()
            Keys.onSpacePressed:generate()
            onTriggered:generate()
        }
    }
}
