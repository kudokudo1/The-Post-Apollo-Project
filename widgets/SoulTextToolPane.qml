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
    readonly property var typography:draft.typographyFor(kind)
    readonly property var fontOptions:draft.fontOptions(kind)
    function fieldValue(key){return typography[key]??values[key];}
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
    Label{visible:!pane.slidersOnly;text:"Font family"}
    SoulCanvasCombo{objectName:"soulTextFontFamily";visible:!pane.slidersOnly;width:parent.width;height:24;model:pane.fontOptions;currentIndex:pane.fontOptions.indexOf(pane.typography.family);onActivated:index=>pane.draft.setField(pane.kind,"family",pane.fontOptions[index])}
    Label{visible:!pane.slidersOnly&&pane.draft.missingFont(pane.kind);text:"Font unavailable · system fallback";color:Colors.yellow}
    Row{visible:!pane.slidersOnly;width:parent.width;spacing:2
        ModeButton{objectName:"soulTextBold";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"Bold";selected:pane.typography.bold;onTriggered:pane.draft.setField(pane.kind,"bold",!pane.typography.bold)}
        ModeButton{objectName:"soulTextItalic";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"Italic";selected:pane.typography.italic;onTriggered:pane.draft.setField(pane.kind,"italic",!pane.typography.italic)}
    }
    SoulCanvasCombo{objectName:"soulTextLayout";visible:!pane.slidersOnly&&pane.kind==="text";width:parent.width;height:24;model:["Paragraph text","Point text"];currentIndex:pane.typography.layout==="point"?1:0;onActivated:index=>pane.draft.setField(pane.kind,"layout",index===1?"point":"paragraph")}
    Label{visible:!pane.slidersOnly&&pane.typography.layout==="point";text:"Point text fits authored content"}
    Label{visible:!pane.slidersOnly&&pane.typography.tracking!==0&&!pane.draft.trackingSupported(pane.kind);text:"Set tracking to 0 for this script";color:Colors.yellow}
    component Field:Column{
        required property string fieldKey
        required property string caption
        required property int minimum
        required property int maximum
        required property int stepSize
        visible:pane.slidersOnly&&(!["width","height"].includes(fieldKey)||pane.typography.layout!=="point");width:parent.width;spacing:1
        id:field
        readonly property int number:fieldKey==="opacity"?pane.layoutDraft.strokeFor(pane.toolKey).opacity:pane.fieldValue(fieldKey)
        function commitNumber(value){if(fieldKey==="opacity")return pane.layoutDraft.setStroke(pane.toolKey,"opacity",value);return pane.draft.setField(pane.kind,fieldKey,value);}
        Row{
            width:parent.width;height:17;spacing:2
            Label{width:Math.max(0,parent.width-46);text:field.caption+(field.fieldKey==="lineHeight"||field.fieldKey==="opacity"?" %":" px")}
            Rectangle{width:44;height:17;color:Colors.dark;border.width:1;border.color:num.activeFocus?Colors.yellow:Colors.rose
                ApolloTextInput{id:num;objectName:"soulTextNumeric_"+field.fieldKey;anchors.fill:parent;anchors.margins:2;color:Colors.white;font.pixelSize:10;horizontalAlignment:TextInput.AlignHCenter;selectByMouse:true;maximumLength:5;validator:IntValidator{bottom:field.minimum;top:field.maximum}
                    Binding{target:num;property:"text";value:String(field.number);when:!num.activeFocus;restoreMode:Binding.RestoreNone}
                    onEditingFinished:{if(acceptableInput)field.commitNumber(Number(text));text=String(field.number);}
                }
            }
        }
        SelectorSlider{
            objectName:"soulTextField_"+parent.fieldKey;width:parent.width;height:22
            selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
            minimumValue:parent.minimum;maximumValue:parent.maximum;valueStep:parent.stepSize
            currentValue:parent.fieldKey==="opacity"?pane.layoutDraft.strokeFor(pane.toolKey).opacity:pane.fieldValue(parent.fieldKey)
            onValueRequested:value=>field.commitNumber(Math.round(value))
        }
    }
    Field{fieldKey:"size";caption:"Font Size";minimum:8;maximum:1000;stepSize:1}
    Field{fieldKey:"width";caption:"Width";minimum:24;maximum:8192;stepSize:4}
    Field{fieldKey:"height";caption:"Height";minimum:24;maximum:8192;stepSize:4}
    Field{fieldKey:"tracking";caption:"Tracking";minimum:Math.max(-20,-Math.floor(pane.values.size/3));maximum:100;stepSize:1}
    Field{fieldKey:"lineHeight";caption:"Line Height";minimum:70;maximum:300;stepSize:1}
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
