import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item{
    id:root
    objectName:"soulPane4ModeOne"
    required property var draft
    readonly property var sets:draft.colorSetDraft
    clip:true
    readonly property real actionCell:Math.max(0,Math.min(18,(width-18-4)/2,height*.20))
    component BlankAction:ActionButton{
        label:"";showLabel:false;accentColor:Colors.white
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        activeFocusOnTab:visible&&enabled
    }
    Row{
        id:topRow
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        spacing:2
        readonly property real actionSize:root.actionCell
        height:Math.max(12,actionSize)
        visible:root.height>=18
        Controls.ComboBox{
            id:choice
            objectName:"soulPane4Choice"
            width:Math.max(1,topRow.width-2*topRow.actionSize-2*topRow.spacing);height:topRow.height
            model:root.sets.choices;textRole:"name"
            currentIndex:Math.max(0,root.sets.choices.findIndex(v=>v.id===root.sets.selectedId))
            font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
            Accessible.name:"Soul Color Set selection"
            onActivated:index=>{root.sets.selectSet(root.sets.choices[index].id);choice.currentIndex=Math.max(0,root.sets.choices.findIndex(v=>v.id===root.sets.selectedId));}
            background:Rectangle{color:Colors.dark;border.color:choice.activeFocus?Colors.yellow:Colors.rose;border.width:1}
            contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;leftPadding:choice.leftPadding}
            indicator:GohuText{x:choice.width-width-1;y:0;width:8;height:choice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            delegate:Controls.ItemDelegate{
                required property int index;required property var modelData
                objectName:"soulPane4ChoiceOption_"+(index+1)
                width:choice.popup.width;height:24;text:modelData.name
                highlighted:choice.highlightedIndex===index
            }
            popup.width:Math.max(116,width)
        }
        BlankAction{
            objectName:"soulPane4TopButton_1"
            width:root.actionCell;height:root.actionCell;visible:width>=6
            Accessible.name:"Pane 4 mode 1 top unassigned button 1"
        }
        SaveButton{
            objectName:"soulPane4TopButton_2"
            width:root.actionCell;height:root.actionCell;visible:width>=6
            available:root.sets.maySave;enabled:available
            Accessible.name:"Save whole Color Set"
            Accessible.description:"Write the current named Color Set to local storage."
            activeFocusOnTab:visible&&available
            Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:500;Controls.ToolTip.text:"Save whole Color Set"
            onSaveRequested:root.sets.save()
        }
    }
    Grid{
        id:bottom
        columns:Math.max(1,Math.min(3,Math.floor((root.width+2)/(root.actionCell+2))))
        spacing:2;visible:root.actionCell>=6
        anchors.right:parent.right;anchors.bottom:parent.bottom
        SaveButton{
            objectName:"soulPane4CornerButton_1"
            width:root.actionCell;height:width
            available:root.sets.mayAdd;enabled:available
            Accessible.name:"Save selected ink to Color Set"
            Accessible.description:"Add the current foreground or transparent ink to the set draft. Save whole set to persist."
            activeFocusOnTab:visible&&available
            Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:500;Controls.ToolTip.text:"Save selected color into set"
            onSaveRequested:root.sets.addColor(root.draft.colorDraft.selectedHex,root.draft.colorDraft.selectedAlpha)
        }
        Repeater{
            model:2
            BlankAction{
                required property int index
                objectName:"soulPane4CornerButton_"+(index+2)
                width:root.actionCell;height:width
                Accessible.name:"Pane 4 mode 1 Corner unassigned button "+(index+2)
            }
        }
    }
    Item{
        id:scrollHost
        anchors.left:parent.left;anchors.right:parent.right
        y:topRow.visible?topRow.height+3:0
        height:Math.max(0,root.height-y-(bottom.visible?bottom.height+3:0))
        clip:true
        Flickable{
            id:scroll
            objectName:"soulPane4ModeOneViewport"
            anchors.fill:parent;anchors.rightMargin:bar.reservedExtent
            contentWidth:width;contentHeight:Math.max(height,content.implicitHeight)
            clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:content;width:scroll.width;spacing:3
                Item{
                    width:parent.width;height:18
                    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:nameField.activeFocus?Colors.magenta:Colors.rose}
                    TextInput{
                        id:nameField;objectName:"soulColorSetName";anchors.fill:parent;anchors.margins:2
                        text:root.sets.name;maximumLength:48;color:Colors.white;font.pixelSize:9
                        readOnly:root.sets.saving;selectByMouse:true;clip:true;verticalAlignment:TextInput.AlignVCenter
                        Accessible.name:"Color Set name";onTextEdited:root.sets.setName(text)
                    }
                }
                GohuText{
                    objectName:"soulPane4ModeStatus";width:parent.width;color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap
                    text:root.sets.colors.length+" COLORS"+(root.sets.dirty?" // UNSAVED":"")
                }
                Grid{
                    id:swatches;width:parent.width;spacing:2
                    columns:Math.max(1,Math.floor((width+spacing)/20))
                    Repeater{
                        model:root.sets.colors
                        ActionButton{
                            required property var modelData
                            required property int index
                            objectName:"soulColorSetSwatch_"+index
                            width:Math.max(1,(swatches.width-(swatches.columns-1)*swatches.spacing)/swatches.columns)
                            height:Math.min(width,25)
                            label:modelData.alpha===0?"∅":"";showLabel:modelData.alpha===0
                            readonly property color sample:modelData.alpha===0?Colors.dark:modelData.hex
                            idleFillColor:sample;hoverFillColor:sample;pressedFillColor:sample;selectedFillColor:sample
                            idleBorderColor:Colors.white;idleBorderWidth:1;accentColor:Colors.white
                            selected:root.draft.colorDraft.selectedAlpha===modelData.alpha&&(modelData.alpha===0||root.draft.colorDraft.selectedHex===modelData.hex)
                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                            Accessible.name:modelData.alpha===0?"Transparent ink":modelData.hex
                            Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:400;Controls.ToolTip.text:Accessible.name
                            activeFocusOnTab:visible&&enabled
                            onLeftClicked:root.sets.chooseColor(index,root.draft.colorDraft)
                        }
                    }
                }
                GohuText{objectName:"soulColorSetNotice";width:parent.width;text:root.sets.notice;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            }
        }
        NeonScrollBar{
            id:bar;objectName:"soulPane4ModeScrollbar";flickable:scroll;geometryHost:scrollHost
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
            visibilityMode:"persistent"
        }
    }
}
