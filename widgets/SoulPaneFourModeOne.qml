import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item{
    id:root
    objectName:historyMode?"soulPane4ColorHistoryMode":"soulPane4ModeOne"
    required property var draft
    property bool historyMode:false
    readonly property var sets:draft.colorSetDraft
    property bool gearOpen:false
    property string gearMode:"colors"
    property string confirmAction:""
    property string confirmId:""
    property string confirmSetId:""
    readonly property bool colorBurnAvailable: !!sets.selectedColor && !sets.saving
        && (!historyMode || (gearOpen && gearMode==="colors"))
    property string draggedId:""
    property int dropIndex:-1
    function requestRemove(kind,id){
        confirmId=id;confirmSetId=sets.selectedId;confirmAction=kind;
    }
    function closeConfirmation(){confirmAction="";confirmId="";confirmSetId="";}
    readonly property string colorBurnKey:colorBurnAvailable?JSON.stringify([sets.selectedId,sets.selectedColor.id,sets.selectedColor.hex,sets.selectedColor.alpha,sets.selectedColor.name]):""
    function commitColorBurn(button,key,token){
        const ok=colorBurnAvailable&&key===colorBurnKey&&sets.removeColor(sets.selectedColorId);
        button.finishBurn(key,token,ok,ok?"":sets.notice||"COLOR CHANGED OR UNAVAILABLE");
    }
    function updateDrop(cell,point){
        const p=cell.mapToItem(swatches,point.x,point.y),stepX=cell.width+swatches.spacing,stepY=cell.height+swatches.spacing;
        if(p.x< -8||p.x>swatches.width+8||p.y< -8||p.y>swatches.height+8){dropIndex=-1;return;}
        dropIndex=Math.max(0,Math.min(sets.colors.length-1,Math.max(0,Math.floor(p.y/stepY))*swatches.columns+Math.max(0,Math.min(swatches.columns-1,Math.floor(p.x/stepX)))));
    }
    function finishDrag(commit){
        const id=draggedId,index=dropIndex;draggedId="";dropIndex=-1;
        if(commit&&id&&index>=0)sets.moveColor(id,index);
    }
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
            onActivated:index=>{root.closeConfirmation();root.sets.selectSet(root.sets.choices[index].id);choice.currentIndex=Math.max(0,root.sets.choices.findIndex(v=>v.id===root.sets.selectedId));}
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
            label:root.draft.tool("settings").glyph;showLabel:true;labelPixelSize:Math.max(8,width*.78);selected:root.gearOpen
            Accessible.name:"Manage Color Sets"
            Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:500;Controls.ToolTip.text:"Manage Color Sets"
            onLeftClicked:{root.gearOpen=!root.gearOpen;root.closeConfirmation();}
        }
        SaveButton{
            objectName:"soulPane4TopButton_2"
            saved:root.sets.savedReceipt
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
        BlankAction{
            objectName:"soulPane4CornerButton_2"
            width:root.actionCell;height:width
            Accessible.name:"Pane 4 mode 1 Corner unassigned button 2"
        }
        BurnButton{
            id:colorBurn
            objectName:"soulPane4CornerButton_3"
            burnTargetKey:root.colorBurnKey
            width:root.actionCell;height:width
            useStandardActionFace:true
            available:root.colorBurnAvailable;interactive:available
            Accessible.name:"Remove selected color from Color Set"
            Accessible.description:burnNotice||"Left twice or right once to remove only the selected stored color; save the set to persist."
            activeFocusOnTab:visible&&available
            keyboardActivationSignal:"leftClicked"
            Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:500;Controls.ToolTip.text:burnNotice||"Burn selected color"
            onBurnArmed:key=>root.closeConfirmation()
            onBurnCommitRequested:(key,token)=>root.commitColorBurn(colorBurn,key,token)
        }
    }
    Item{
        id:scrollHost
        anchors.left:parent.left;anchors.right:parent.right
        y:topRow.visible?topRow.height+3:0
        height:Math.max(0,root.height-y-(bottom.visible?bottom.height+3:0))
        clip:true
        Loader{
            anchors.fill:parent;active:root.historyMode&&!root.gearOpen
            sourceComponent:SoulPaneFourColorHistory{draft:root.draft.colorDraft}
        }
        Flickable{
            visible:!root.historyMode||root.gearOpen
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
                    ApolloTextInput{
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
                Column{
                    objectName:"soulColorSetGearMenu";width:parent.width;spacing:2;visible:root.gearOpen
                    Row{
                        width:parent.width;height:20;spacing:2
                        ModeButton{objectName:"soulColorSetManageSets";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"SETS";selected:root.gearMode==="sets";onTriggered:{root.gearMode="sets";root.closeConfirmation();}}
                        ModeButton{objectName:"soulColorSetManageColors";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"COLORS";selected:root.gearMode==="colors";onTriggered:{root.gearMode="colors";root.closeConfirmation();}}
                    }
                    Column{
                        width:parent.width;spacing:2;visible:root.gearMode==="sets"
                        GohuText{width:parent.width;text:"Set "+(root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)+1)+" / "+root.sets.working.sets.length;color:Colors.cyan;font.pixelSize:9}
                        Row{
                            width:parent.width;height:20;spacing:2
                            ModeButton{objectName:"soulColorSetPrevious";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"‹ SET";interactive:root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)>0;onTriggered:{const i=root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId);root.sets.selectSet(root.sets.working.sets[i-1].id);}}
                            ModeButton{objectName:"soulColorSetNext";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"SET ›";interactive:root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)<root.sets.working.sets.length-1;onTriggered:{const i=root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId);root.sets.selectSet(root.sets.working.sets[i+1].id);}}
                        }
                        Row{
                            width:parent.width;height:20;spacing:2
                            ModeButton{objectName:"soulColorSetMoveEarlier";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"↑ MOVE";interactive:root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)>0;onTriggered:root.sets.moveSet(root.sets.selectedId,root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)-1)}
                            ModeButton{objectName:"soulColorSetMoveLater";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"↓ MOVE";interactive:root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)<root.sets.working.sets.length-1;onTriggered:root.sets.moveSet(root.sets.selectedId,root.sets.working.sets.findIndex(s=>s.id===root.sets.selectedId)+1)}
                        }
                        Row{
                            width:parent.width;height:20;spacing:2
                            ModeButton{objectName:"soulColorSetNew";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"+ SET";onTriggered:root.sets.selectSet("")}
                            ModeButton{objectName:"soulColorSetDelete";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"DELETE";interactive:root.sets.working.sets.length>1;onTriggered:root.requestRemove("set",root.sets.selectedId)}
                        }
                    }
                    Column{
                        width:parent.width;spacing:2;visible:root.gearMode==="colors"
                        GohuText{width:parent.width;text:root.sets.selectedColor?root.sets.selectedColor.hex:"SELECT A COLOR";color:Colors.cyan;font.pixelSize:9}
                        Item{
                            width:parent.width;height:18;visible:!!root.sets.selectedColor
                            Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:colorName.activeFocus?Colors.magenta:Colors.rose}
                            ApolloTextInput{id:colorName;objectName:"soulColorSetColorName";anchors.fill:parent;anchors.margins:2
                                text:root.sets.selectedColor?.name??"";color:Colors.white;font.pixelSize:9;clip:true;maximumLength:48;selectByMouse:true
                                Accessible.name:"Selected color name"
                                property string editingId:""
                                onActiveFocusChanged:if(activeFocus)editingId=root.sets.selectedColorId
                                onEditingFinished:if(editingId){root.sets.renameColor(editingId,text);editingId="";}
                                Keys.onEscapePressed:event=>{editingId="";text=root.sets.selectedColor?.name??"";focus=false;event.accepted=true;}
                            }
                        }
                        Row{
                            width:parent.width;height:20;spacing:2;visible:!!root.sets.selectedColor
                            ModeButton{objectName:"soulColorSetColorEarlier";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"‹ MOVE";interactive:root.sets.colors.findIndex(c=>c.id===root.sets.selectedColorId)>0;onTriggered:root.sets.moveColor(root.sets.selectedColorId,root.sets.colors.findIndex(c=>c.id===root.sets.selectedColorId)-1)}
                            ModeButton{objectName:"soulColorSetColorLater";width:(parent.width-2)/2;height:20;textOnly:true;labelText:"MOVE ›";interactive:root.sets.colors.findIndex(c=>c.id===root.sets.selectedColorId)<root.sets.colors.length-1;onTriggered:root.sets.moveColor(root.sets.selectedColorId,root.sets.colors.findIndex(c=>c.id===root.sets.selectedColorId)+1)}
                        }
                        ModeButton{objectName:"soulColorSetColorDelete";width:parent.width;height:20;textOnly:true;labelText:"DELETE COLOR";visible:!!root.sets.selectedColor;onTriggered:root.requestRemove("color",root.sets.selectedColorId)}
                    }
                    ModeButton{objectName:"soulColorSetDiscard";width:parent.width;height:20;textOnly:true;labelText:"DISCARD UNSAVED";interactive:root.sets.dirty;onTriggered:root.requestRemove("discard","")}
                    Row{
                        id:confirmationRow
                        width:parent.width;height:22;spacing:2;visible:root.confirmAction!==""
                        ModeButton{objectName:"soulColorSetConfirm";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"CONFIRM";onTriggered:{
                            const kind=root.confirmAction,id=root.confirmId,setId=root.confirmSetId;root.closeConfirmation();
                            if(kind==="color"){if(root.sets.selectedId===setId&&root.sets.colors.some(c=>c.id===id)&&!root.sets.saving)root.sets.removeColor(id);}
                            else if(kind==="set")root.sets.removeSet(id,true);else if(kind==="discard")root.sets.cancelEdits(true);
                        }}
                        ModeButton{objectName:"soulColorSetCancel";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"CANCEL";onTriggered:root.closeConfirmation()}
                    }
                }
                Grid{
                    id:swatches;width:parent.width;spacing:2
                    columns:Math.max(1,Math.floor((width+spacing)/36))
                    Repeater{
                        model:root.sets.colors
                        Item{
                            id:cell
                            required property var modelData
                            required property int index
                            width:Math.max(1,(swatches.width-(swatches.columns-1)*swatches.spacing)/swatches.columns)
                            height:32
                            ActionButton{
                                objectName:"soulColorSetSwatch_"+cell.index
                                width:parent.width;height:21
                                label:cell.modelData.alpha===0?"∅":"";showLabel:cell.modelData.alpha===0
                                readonly property color sample:cell.modelData.alpha===0?Colors.dark:cell.modelData.hex
                                idleFillColor:sample;hoverFillColor:sample;pressedFillColor:sample;selectedFillColor:sample
                                idleBorderColor:Colors.white;idleBorderWidth:1;accentColor:Colors.white
                                selected:root.sets.selectedColorId===cell.modelData.id
                                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                Accessible.name:cell.modelData.name
                                Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:400;Controls.ToolTip.text:cell.modelData.name+" // "+cell.modelData.hex
                                activeFocusOnTab:visible&&enabled
                                onLeftClicked:{root.closeConfirmation();root.sets.chooseColor(cell.index,root.draft.colorDraft);}
                            }
                            GohuText{anchors.bottom:parent.bottom;width:parent.width;height:10;text:cell.modelData.name;color:Colors.white;font.pixelSize:8;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
                            Rectangle{anchors.fill:parent;visible:root.draggedId!==""&&root.dropIndex===cell.index;color:"#26000000";border.width:1;border.color:Colors.magenta;z:4}
                            DragHandler{
                                id:drag;target:null;acceptedButtons:Qt.LeftButton
                                enabled:!root.sets.saving
                                onActiveChanged:{
                                    if(active){root.draggedId=cell.modelData.id;root.updateDrop(cell,centroid.position);}
                                    else if(root.draggedId===cell.modelData.id)root.finishDrag(true);
                                }
                                onActiveTranslationChanged:if(active)root.updateDrop(cell,centroid.position)
                                onCanceled:if(root.draggedId===cell.modelData.id)root.finishDrag(false)
                            }
                        }
                    }
                }
                GohuText{objectName:"soulColorSetNotice";width:parent.width;text:root.sets.notice;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            }
        }
        NeonScrollBar{
            id:bar;objectName:"soulPane4ModeScrollbar";flickable:scroll.visible?scroll:null;geometryHost:scrollHost
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
            visibilityMode:"persistent"
        }
    }
}
