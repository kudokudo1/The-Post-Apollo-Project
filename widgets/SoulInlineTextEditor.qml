import QtQuick
import "../components"
// Temporary native editor at the actual art-space placement. No artwork
// writes until the owning viewport accepts the exact document/layer receipt.
Item{
    id:root
    required property var draft
    required property var layoutDraft
    required property real zoom
    readonly property var fields:draft.fields("text")
    readonly property var typography:draft.typographyFor("text")
    readonly property color ink:draft.context("text")&&!draft.recolor("text")?draft.context("text").expected.ink.hex:layoutDraft.colorDraft.selectedHex
    readonly property real luminance:.2126*ink.r+.7152*ink.g+.0722*ink.b
    signal commitRequested()
    signal cancelRequested()
    Rectangle{anchors.fill:parent;color:root.luminance<.35?"#f0eef2":Colors.black;opacity:.9;border.color:Colors.yellow;border.width:1}
    Flickable{
        id:scroll;anchors.fill:parent;anchors.margins:Math.max(2,2*root.zoom);clip:true;contentWidth:root.typography.layout==="point"?Math.max(width,editor.contentWidth):width;contentHeight:Math.max(height,editor.contentHeight);boundsBehavior:Flickable.StopAtBounds
        ApolloTextEdit{
            id:editor;objectName:"soulInlineTextInput";width:scroll.width;height:Math.max(scroll.height,contentHeight)
            Binding{target:editor;property:"text";value:root.fields.text;when:!editor.activeFocus;restoreMode:Binding.RestoreNone}
            textFormat:TextEdit.PlainText;wrapMode:root.typography.layout==="point"?TextEdit.NoWrap:TextEdit.Wrap;selectByMouse:true
            color:root.ink;font.family:root.typography.family;font.bold:root.typography.bold;font.italic:root.typography.italic;font.letterSpacing:root.typography.tracking*root.zoom;font.pixelSize:Math.max(8,Math.min(2048,root.fields.size*root.zoom))
            horizontalAlignment:root.fields.align==="center"?TextEdit.AlignHCenter:root.fields.align==="right"?TextEdit.AlignRight:TextEdit.AlignLeft
            Accessible.name:"Text at canvas point";clip:true
            onTextChanged:if(activeFocus&&!root.draft.setField("text","text",text)){const pos=cursorPosition;text=root.fields.text;cursorPosition=Math.min(pos,text.length);}
            Keys.onPressed:event=>{
                if(event.key===Qt.Key_Escape){event.accepted=true;root.cancelRequested();}
                else if((event.key===Qt.Key_Return||event.key===Qt.Key_Enter)&&(event.modifiers&Qt.ControlModifier)){event.accepted=true;root.commitRequested();}
            }
        }
    }
    Row{
        anchors.top:parent.bottom;anchors.right:parent.right;spacing:2;height:22
        ConfirmModeButton{objectName:"soulInlineTextApply";confirmationCaption:"Confirm text edit";width:32;height:parent.height;textOnly:true;bordered:true;labelText:"OK";interactive:!!root.fields.text.trim();onTriggered:root.commitRequested()}
        SoulCancelButton{objectName:"soulInlineTextCancel";width:24;height:parent.height;label:"X";onTriggered:root.cancelRequested()}
    }
    Component.onCompleted:Qt.callLater(()=>{editor.forceActiveFocus();editor.cursorPosition=editor.text.length;})
}
