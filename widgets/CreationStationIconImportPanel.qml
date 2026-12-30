import QtQuick
import "../components"

SectionFrame {
    id:importPanel
    // The same square-frame import tool in Magick or a contextual editor.
    // Only the caller's existing catalog/reader owns file validation.
    required property var draft
    property bool picking:false
    signal chooseRequested()
    signal previewRequested()
    signal clearRequested()
    objectName:"creationStationIconImportPanel"
    inset:4;fillColor:Colors.black;fillOpacity:.45;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    GohuText {
        id:title;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:14
        text:"ICON // IMPORT";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
    }
    GohuText {
        anchors.top:title.bottom;anchors.topMargin:3;anchors.bottom:notice.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right
        text:importPanel.draft.importedIcon?"PNG SOURCE\n"+importPanel.draft.importedIcon.source.width+" × "+importPanel.draft.importedIcon.source.height+"\nSESSION PREVIEW ONLY"
            :"PNG // LOCAL ONLY\nSVG IMPORT NOT CONNECTED\nNO INSTALL / SAVE"
        textFormat:Text.PlainText;wrapMode:Text.WordWrap;clip:true
        color:Colors.cyan;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
    }
    GohuText {
        id:notice;objectName:"creationStationIconImportNotice"
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:buttons.top;anchors.bottomMargin:3
        height:20;text:importPanel.draft.importNotice
        color:Colors.cyan;font.pixelSize:8;wrapMode:Text.WordWrap;clip:true
    }
    Column {
        id:buttons;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:3
        ModeButton {
            objectName:"creationStationIconImport"
            width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"IMPORT"
            enabled:!importPanel.picking;Accessible.name:"Choose a local PNG icon"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:importPanel.chooseRequested();Keys.onReturnPressed:importPanel.chooseRequested();Keys.onSpacePressed:importPanel.chooseRequested()
        }
        ModeButton {
            objectName:"creationStationIconImportPreview"
            width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"PREVIEW"
            enabled:!!importPanel.draft.importedIcon&&!importPanel.picking;selected:importPanel.draft.importedSelected
            Accessible.name:"Preview imported PNG";activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:importPanel.previewRequested();Keys.onReturnPressed:importPanel.previewRequested();Keys.onSpacePressed:importPanel.previewRequested()
        }
        ModeButton {
            objectName:"creationStationIconImportClear"
            width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"CLEAR"
            enabled:!!importPanel.draft.importedIcon&&!importPanel.picking;Accessible.name:"Clear session imported PNG"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onTriggered:importPanel.clearRequested();Keys.onReturnPressed:importPanel.clearRequested();Keys.onSpacePressed:importPanel.clearRequested()
        }
    }
}
