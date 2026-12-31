import QtQuick
import "../components"

// P2 contextual text authoring. Actual document owner admits explicit
// placement/update; this component never changes artwork while typing.
Column{
    id:pane
    objectName:"soulTextToolPane"
    required property var layoutDraft
    required property var doc
    required property string kind
    property bool slidersOnly:false
    onSlidersOnlyChanged:if(slidersOnly)editor.focus=false
    readonly property var draft:layoutDraft.textDraft
    readonly property var values:draft.fields(kind)
    readonly property var editing:draft.context(kind)
    readonly property string toolKey:kind==="bubble"?"3:3":"3:2"
    spacing:2
    height:implicitHeight
    component Label:GohuText{width:parent.width;height:15;font.pixelSize:9;color:Colors.white;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
    Label{visible:!pane.slidersOnly;text:pane.editing?"Editing "+pane.editing.id:pane.kind==="text"?"Click canvas · type · Ctrl+Enter":"Type text · click canvas to place";color:Colors.yellow;objectName:"soulTextPlacementStatus"}
    Item{
        visible:!pane.slidersOnly
        width:parent.width;height:52
        Rectangle{anchors.fill:parent;color:Colors.black;border.width:1;border.color:editor.activeFocus?Colors.yellow:Colors.rose}
        Flickable{id:editScroll;anchors.fill:parent;anchors.margins:3;clip:true;contentWidth:width;contentHeight:Math.max(height,editor.contentHeight);boundsBehavior:Flickable.StopAtBounds
            ApolloTextEdit{
                id:editor;objectName:"soulTextContentEditor"
                width:editScroll.width;height:Math.max(editScroll.height,contentHeight)
                textFormat:TextEdit.PlainText;wrapMode:TextEdit.WrapAnywhere;selectByMouse:true
                color:Colors.white;font.pixelSize:11;clip:true
                Accessible.name:pane.kind==="bubble"?"Speech bubble text":"Artwork text"
                Binding{target:editor;property:"text";value:pane.values?.text??"";when:!editor.activeFocus}
                onTextChanged:if(activeFocus&&!pane.draft.setField(pane.kind,"text",text)){const cursor=cursorPosition;text=pane.values.text;cursorPosition=Math.min(cursor,text.length);}
            }
        }
        GohuText{anchors.fill:parent;anchors.margins:4;visible:!editor.activeFocus&&!editor.text;text:"Enter plain text";color:Colors.white;opacity:.50;font.pixelSize:9;elide:Text.ElideRight}
    }
    Label{visible:!pane.slidersOnly;objectName:"soulTextCharacters";text:(pane.values?.text.length??0)+"/512"}
    component Field:Column{
        required property string fieldKey
        required property string caption
        required property int minimum
        required property int maximum
        required property int stepSize
        visible:pane.slidersOnly;width:parent.width;spacing:1
        Label{text:parent.caption+" "+(parent.fieldKey==="opacity"?pane.layoutDraft.strokeFor(pane.toolKey).opacity+"%":pane.values[parent.fieldKey]+"px")}
        SelectorSlider{
            objectName:"soulTextField_"+parent.fieldKey;width:parent.width;height:22
            selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
            minimumValue:parent.minimum;maximumValue:parent.maximum;valueStep:parent.stepSize
            currentValue:parent.fieldKey==="opacity"?pane.layoutDraft.strokeFor(pane.toolKey).opacity:pane.values[parent.fieldKey]
            onValueRequested:value=>{if(parent.fieldKey==="opacity")pane.layoutDraft.setStroke(pane.toolKey,"opacity",Math.round(value));else pane.draft.setField(pane.kind,parent.fieldKey,Math.round(value));}
        }
    }
    Field{fieldKey:"size";caption:"Font";minimum:8;maximum:200;stepSize:1}
    Field{fieldKey:"width";caption:"Width";minimum:24;maximum:2048;stepSize:4}
    Field{fieldKey:"height";caption:"Height";minimum:24;maximum:2048;stepSize:4}
    Field{fieldKey:"opacity";caption:"Opacity";minimum:0;maximum:100;stepSize:1}
    Row{
        visible:!pane.slidersOnly;width:parent.width;spacing:2
        Repeater{
            model:[{id:"left",label:"L"},{id:"center",label:"C"},{id:"right",label:"R"}]
            ModeButton{required property var modelData;objectName:"soulTextAlign_"+modelData.id;width:(pane.width-4)/3;height:22;textOnly:true;labelText:modelData.label;selected:pane.values.align===modelData.id;Accessible.name:modelData.id+" text alignment";onTriggered:pane.draft.setField(pane.kind,"align",modelData.id)}
        }
    }
    Label{visible:!pane.slidersOnly&&pane.kind==="bubble";text:"Front ink text · back ink body"}
    ModeButton{objectName:"soulTextCurrentInk";visible:!pane.slidersOnly&&!!pane.editing;width:parent.width;height:22;textOnly:true;labelText:"Use current inks";selected:pane.draft.recolor(pane.kind);onTriggered:pane.draft.setRecolor(pane.kind,!pane.draft.recolor(pane.kind))}
    Row{
        width:parent.width;spacing:2;visible:!pane.slidersOnly&&!!pane.editing&&!pane.draft.inlineActive
        ModeButton{objectName:"soulTextUpdate";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"Update";enabled:!!pane.values.text.trim().length;onTriggered:{
            const receipt=pane.editing,recipe=pane.draft.recipe(pane.kind,pane.layoutDraft.colorDraft.gradientColors(),pane.layoutDraft.strokeFor(pane.toolKey).opacity);
            if(pane.doc.updateText(receipt,recipe)){
                const l=pane.doc.selectedLayer(pane.doc.selectedBoard),mark=l?.content.find(v=>v.id===receipt.id);
                if(mark)pane.draft.beginEdit(receipt.boardId,receipt.layerId,mark);
            }
        }}
        ModeButton{objectName:"soulTextNew";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"New";onTriggered:pane.draft.clearEdit(pane.kind)}
    }
}
