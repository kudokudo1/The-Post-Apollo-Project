import QtQuick
import "../components"
Item{
    id:root
    objectName:"soulCanvasImportDialog"
    required property var doc
    required property var archive
    signal closeRequested()
    signal shelfRequested()
    readonly property bool ready:!!doc.fileObjectReceipt("new")&&!archive.busy
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true}
    Column{
        anchors.fill:parent;anchors.margins:8;spacing:6
        Row{width:parent.width;height:26
            SoulMenuHashText{width:parent.width-exit.width;height:parent.height;verticalAlignment:Text.AlignVCenter;text:"IMPORT INTO CANVAS";color:Colors.yellow;font.pixelSize:11}
            CrossCloseButton{id:exit;objectName:"soulCanvasImportClose";height:parent.height;width:height*17/16;onCloseRequested:root.closeRequested()}
        }
        SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap;text:"Import an artwork copy into the current editable canvas as a transformable File Object layer. The original local file and Save target remain unchanged."}
        SoulSettingsModeButton{objectName:"soulCanvasImportShelf";width:parent.width;height:30;textOnly:true;labelText:"CREDENZA FILE";interactive:root.ready;onTriggered:root.shelfRequested()}
        SoulSettingsModeButton{objectName:"soulCanvasImportClipboard";width:parent.width;height:30;textOnly:true;labelText:"CLIPBOARD IMAGE";interactive:root.ready;onTriggered:if(archive.importFileObject("new","clipboard"))root.closeRequested()}
        SoulSettingsModeButton{objectName:"soulCanvasImportPhoto";width:parent.width;height:30;textOnly:true;labelText:"PHOTO PICKER";interactive:root.ready;onTriggered:if(archive.importFileObject("new","photo"))root.closeRequested()}
        SoulMenuHashText{width:parent.width;visible:!root.ready;color:Colors.rose;font.pixelSize:9;wrapMode:Text.Wrap;text:"CURRENT CANVAS OR LAYER NOT READY FOR IMPORT"}
        SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:archive.notice}
    }
}
