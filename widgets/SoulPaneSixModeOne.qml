import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulToolPacking.js" as Packing
import "SoulTransparencyPaint.js" as Guide
import "SoulBlendPolicy.js" as Blend

// Independent neutral settings for Pane 6 / Mode 1. No artwork or audio writes.
Item{
    id:root
    objectName:"soulPane6ModeOne"
    required property var draft
    property var viewport:null
    readonly property var board:viewport?.doc.selectedBoard??null
    readonly property int guideOpacity:Guide.coverage(board?.guideOpacity)
    readonly property var layers:viewport?.doc.layerList(board)??[]
    readonly property var rows:viewport?.doc.layerRows(board)??[]
    property var deleteCandidate:null
    property alias layerDeletePopup:deleteDialog
    function requestDelete(){const l=selectedLayer;if(!l)return false;if(l.locked){viewport.doc.notice="LAYER LOCKED";return false;}if(!l.content.length){const ok=viewport.doc.deleteLayer(l.id,false);if(ok)viewport.forceActiveFocus();return ok;}deleteCandidate={boardId:board.id,id:l.id,name:l.name};deleteDialog.open();return true;}
    readonly property var selectedLayer:viewport?.doc.selectedLayer(board)??null
    readonly property var tags:viewport?.doc.tagList(board)??[]
    readonly property string selectedTag:selectedLayer?.tagId??"none"
    property string editingLayer:""
    function setOpacity(value){return viewport?.doc.setGuideOpacity(value)??false;}
    clip:true
    component Choice:Controls.ComboBox{
        id:choice
        required property int choiceIndex
        objectName:"soulPane6Choice_"+(choiceIndex+1)
        model:["1","2","3"]
        currentIndex:root.draft.pane6Choices[choiceIndex]-1
        font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
        Accessible.name:"Pane 6 choice "+(choiceIndex+1)
        onActivated:index=>root.draft.setPane6Choice(choiceIndex,index+1)
        background:Rectangle{color:Colors.dark;border.color:choice.activeFocus?Colors.yellow:Colors.rose;border.width:1}
        contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;leftPadding:choice.leftPadding}
        indicator:GohuText{x:choice.width-width-1;y:0;width:8;height:choice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
        delegate:Controls.ItemDelegate{
            required property int index
            required property string modelData
            objectName:"soulPane6Choice_"+(choice.choiceIndex+1)+"Option_"+(index+1)
            width:choice.popup.width;height:24;text:modelData
            highlighted:choice.highlightedIndex===index
        }
        popup.width:Math.max(64,width)
    }
    readonly property bool inlineOpacity:width>=112
    Row{
        id:choiceRow
        anchors.top:parent.top;anchors.left:parent.left
        width:root.inlineOpacity?58:root.width
        height:24;spacing:2
        visible:root.width>=30&&root.height>=24
        Controls.ComboBox{
            id:tagChoice;objectName:"soulPane6Choice_1"
            property alias customTagPopup:customTag
            width:root.inlineOpacity?24:Math.floor((choiceRow.width-choiceRow.spacing)*.40);height:choiceRow.height
            model:root.tags.concat([{id:"new",name:"+ Custom tag",hex:"transparent"}]);textRole:"name"
            currentIndex:Math.max(0,root.tags.findIndex(t=>t.id===root.selectedTag));enabled:!!root.selectedLayer
            Accessible.name:"Layer color tag";font.pixelSize:9;leftPadding:2;rightPadding:8
            background:Rectangle{color:Colors.dark;border.width:1;border.color:Colors.rose}
            contentItem:Rectangle{color:"transparent";Rectangle{anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:8;height:8;color:root.tags[tagChoice.currentIndex]?.hex??"transparent";border.width:1;border.color:Colors.white}GohuText{anchors.left:parent.left;anchors.leftMargin:10;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;text:tagChoice.displayText;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}}
            indicator:GohuText{x:tagChoice.width-width-1;y:0;width:8;height:tagChoice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            delegate:Controls.ItemDelegate{required property int index;required property var modelData;objectName:"soulLayerTagOption_"+modelData.id;width:tagChoice.popup.width;height:24;text:modelData.name;highlighted:tagChoice.highlightedIndex===index;contentItem:Row{spacing:5;Rectangle{width:12;height:12;anchors.verticalCenter:parent.verticalCenter;color:modelData.hex;border.color:Colors.white;border.width:1}GohuText{text:modelData.name;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;height:parent.height}}}
            popup.width:Math.max(135,width)
            onActivated:index=>{const item=model[index];if(item?.id==="new"){tagName.text="";tagHex.text=root.draft.colorDraft.selectedHex;Qt.callLater(()=>{tagChoice.currentIndex=Math.max(0,root.tags.findIndex(t=>t.id===root.selectedTag));customTag.open();});}else if(item)root.viewport.doc.setLayerTag(root.selectedLayer.id,item.id);}
        }
        Controls.ComboBox{
            id:blendChoice;objectName:"soulPane6Choice_2"
            width:root.inlineOpacity?32:choiceRow.width-choiceRow.spacing-Math.floor((choiceRow.width-choiceRow.spacing)*.40);height:choiceRow.height
            model:Blend.modes;textRole:"label";currentIndex:Math.max(0,Blend.modes.findIndex(m=>m.id===(root.selectedLayer?.blendMode??"normal")))
            enabled:!!root.selectedLayer&&!root.selectedLayer.locked;Accessible.name:"Layer blend mode"
            font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
            background:Rectangle{color:Colors.dark;border.color:blendChoice.activeFocus?Colors.yellow:Colors.rose;border.width:1}
            contentItem:GohuText{text:blendChoice.displayText;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;leftPadding:blendChoice.leftPadding}
            indicator:GohuText{x:blendChoice.width-width-1;y:0;width:8;height:blendChoice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            delegate:Controls.ItemDelegate{required property int index;required property var modelData;objectName:"soulBlendOption_"+modelData.id;width:blendChoice.popup.width;height:24;text:modelData.label;highlighted:blendChoice.highlightedIndex===index}
            popup.width:Math.max(145,width)
            onActivated:index=>{if(!root.viewport.doc.setLayerBlend(root.selectedLayer.id,Blend.modes[index].id))Qt.callLater(()=>blendChoice.currentIndex=Math.max(0,Blend.modes.findIndex(m=>m.id===(root.selectedLayer?.blendMode??"normal"))));}
        }
    }
    Controls.Popup{
        id:customTag;objectName:"soulCustomLayerTagPopup";width:170;height:114
        x:Math.max(0,Math.min(root.width-width,tagChoice.x));y:tagChoice.height+2
        background:Rectangle{color:Colors.dark;border.width:1;border.color:Colors.rose}
        Column{anchors.fill:parent;spacing:3
            GohuText{text:"NEW COLOR TAG";color:Colors.yellow;font.pixelSize:10;width:parent.width;height:16}
            TextInput{id:tagName;objectName:"soulCustomLayerTagName";width:parent.width;height:22;maximumLength:48;color:Colors.white;selectByMouse:true;font.pixelSize:10;Rectangle{anchors.fill:parent;z:-1;color:Colors.black;border.width:1;border.color:Colors.rose}}
            TextInput{id:tagHex;objectName:"soulCustomLayerTagHex";width:parent.width;height:22;maximumLength:7;color:Colors.white;selectByMouse:true;font.pixelSize:10;Rectangle{anchors.fill:parent;z:-1;color:/^#[0-9a-fA-F]{6}$/.test(tagHex.text)?tagHex.text:Colors.black;border.width:1;border.color:Colors.rose;opacity:.35}}
            ModeButton{objectName:"soulCustomLayerTagSave";width:parent.width;height:22;textOnly:true;labelText:"SAVE TAG";onTriggered:if(root.viewport.doc.createLayerTag(tagName.text,tagHex.text))customTag.close()}
        }
    }
    Item{
        id:opacityRow
        x:root.inlineOpacity?choiceRow.width+2:0;y:root.inlineOpacity?0:choiceRow.height+4
        width:Math.max(0,root.width-x)
        height:24;visible:choiceRow.visible&&root.height>=y+height
        Controls.Slider{
        id:opacitySlider
        objectName:"soulPane6OpacitySlider"
        anchors.left:parent.left;anchors.right:readback.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
        height:16;visible:width>=12
        from:0;to:100;stepSize:1;value:root.guideOpacity;enabled:!!root.board
        leftPadding:3;rightPadding:3;topPadding:0;bottomPadding:0
        Accessible.name:"Pane 6 opacity"
        onMoved:root.setOpacity(value)
        background:Rectangle{
            x:opacitySlider.leftPadding;y:opacitySlider.topPadding+opacitySlider.availableHeight/2-height/2
            width:opacitySlider.availableWidth;height:10;color:Colors.black
            border.color:Colors.dark;border.width:1
            Canvas{
                id:guideTrack
                objectName:"soulPane6OpacityGuideTrack"
                anchors.fill:parent;anchors.margins:1
                readonly property var mode:root.board?.skyGuide??null
                readonly property int seed:root.board?.skySeed??0
                readonly property var stars:root.viewport?.guideStars??[]
                onModeChanged:requestPaint()
                onSeedChanged:requestPaint()
                onStarsChanged:requestPaint()
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                renderTarget:Canvas.Image
                onPaint:{
                    const ctx=getContext("2d");
                    if(width<=0||height<=0)return;
                    // Same active guide geometry and solid endpoint as main and navigator.
                    // The compact fader uses a continuous readable guide-to-gray legend.
                    const span=Math.max(100,width),oy=mode&&mode.mode!=="checker"?(span-height)/2:0;
                    Guide.paintTrack(ctx,width,height,.40,seed,mode,stars,0,oy,span,span,6);
                }
            }
        }
        handle:Rectangle{
            objectName:"soulPane6OpacityHandle"
            x:opacitySlider.leftPadding+opacitySlider.visualPosition*(opacitySlider.availableWidth-width)
            y:opacitySlider.topPadding+opacitySlider.availableHeight/2-height/2
            width:6;height:10;color:opacitySlider.pressed?Colors.yellow:Colors.white
            border.width:1;border.color:Colors.rose;radius:0
        }
    }
        GohuText{
            id:readback
            objectName:"soulPane6OpacityReadback"
            anchors.right:arrows.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
            width:root.inlineOpacity?24:Math.min(24,Math.max(16,opacityRow.width*.32));height:parent.height
            text:root.board?root.guideOpacity+"%":"—";font.pixelSize:8;color:Colors.white;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
            WheelHandler{
                target:null;blocking:true;acceptedModifiers:Qt.KeyboardModifierMask
                onWheel:event=>{const delta=event.angleDelta.y||event.pixelDelta.y;if(delta)root.setOpacity(root.guideOpacity+(delta>0?1:-1));event.accepted=true;}
            }
        }
        Column{
            id:arrows
            anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
            width:root.inlineOpacity?12:Math.min(12,Math.max(8,opacityRow.width*.18));spacing:1
            Repeater{
                model:["▲","▼"]
                ModeButton{
                    required property int index
                    required property string modelData
                    objectName:"soulPane6OpacityArrow_"+(index===0?"up":"down")
                    width:arrows.width;height:11;textOnly:true;bordered:false;labelFontSize:8;labelText:modelData
                    Accessible.name:index===0?"Increase Pane 6 opacity":"Decrease Pane 6 opacity"
                    enabled:!!root.board;onTriggered:root.setOpacity(root.guideOpacity+(index===0?1:-1))
                }
            }
        }
    }
    Item{
        id:lowerHost
        anchors.top:opacityRow.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right
        height:Math.max(0,Math.min(bodyMinimum+8,root.height-opacityRow.y-opacityRow.height-8-36))
        visible:opacityRow.visible&&height>=16;clip:true
        function plan(w,h){
            const side=w>=190,firstW=side?116:w,choiceW=side?w-firstW-2:w;
            const first=Packing.packing(5,firstW,0,true,5),cols=Math.max(1,Math.min(3,Math.floor(choiceW/30)));
            const single=Math.min(18,Math.max(16,(w-2)/2));
            const clusterW=Math.max(0,w-single-2)+6,cluster=Packing.packing(8,clusterW,0,true,8);
            const firstMin=first?first.rows*18-2+10:10,clusterMin=cluster?cluster.rows*18-2+10:0;
            const choice= Math.ceil(3/cols)*25;
            const minimum=(side?Math.max(firstMin,choice+4):firstMin+choice)+8+Math.max(single,clusterMin);
            const naturalFirst=first?first.height:10,naturalCluster=cluster?cluster.height:0;
            const natural=(side?Math.max(naturalFirst,choice+4):naturalFirst+choice)+8+Math.max(single,naturalCluster);
            const fraction=Math.max(0,Math.min(1,(h-minimum)/Math.max(1,natural-minimum)));
            return {minimum,firstHeight:Math.floor(firstMin+(naturalFirst-firstMin)*fraction),
                clusterHeight:Math.floor(clusterMin+(naturalCluster-clusterMin)*fraction)};
        }
        readonly property real bodyMinimum:plan(width,0).minimum
        readonly property bool scrollNeeded:bodyMinimum>height
        readonly property bool gutter:scrollNeeded&&width>=55
        Flickable{
            id:lowerView;objectName:"soulPane6LowerViewport"
            anchors.fill:parent;anchors.rightMargin:lowerHost.gutter?17:0
            clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            contentWidth:width;contentHeight:Math.max(height,secondRow.y+secondRow.height)
            interactive:contentHeight>height
            Item{
                id:lowerGrid
                readonly property bool sideBySide:lowerView.width>=190
                width:sideBySide?116:lowerView.width
                readonly property var fit:Packing.packing(5,width,lowerHost.plan(lowerView.width,lowerView.height).firstHeight,false,5)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:fit?fit.height:10
                Repeater{
                    model:5
                    ActionButton{
                        required property int index
                        objectName:"soulPane6LowerButton_"+(index+1)
                        width:lowerGrid.cell;height:width
                        x:(lowerGrid.width-(lowerGrid.columns*(width+2)-2))/2+(index%lowerGrid.columns)*(width+2)
                        y:5+Math.floor(index/lowerGrid.columns)*(height+2)
                        visible:width>=16&&Packing.complete(y,height,lowerView.contentY,lowerView.height)
                        label:index===3?(root.selectedLayer?.locked?"":"☍"):"";showLabel:index===3;selected:index===3&&!!root.selectedLayer?.locked;accentColor:Colors.white
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        Accessible.name:index===3?"Lock or unlock selected layer":"Unassigned Pane 6 button "+(index+1)
                        onLeftClicked:if(index===3&&root.selectedLayer)root.viewport.doc.setLayerLocked(root.selectedLayer.id,!root.selectedLayer.locked)
                    }
                }
            }
            Item{
                id:lowerChoices
                x:lowerGrid.sideBySide?lowerGrid.width+2:0;y:lowerGrid.sideBySide?4:lowerGrid.height
                width:lowerGrid.sideBySide?lowerView.width-x:lowerView.width;height:Math.ceil(3/columns)*25
                readonly property int columns:Math.max(1,Math.min(3,Math.floor(width/30)))
                Repeater{
                    model:3
                    Choice{
                        required property int index
                        choiceIndex:index+2;width:(lowerChoices.width-(lowerChoices.columns-1)*2)/lowerChoices.columns;height:24
                        x:(index%lowerChoices.columns)*(width+2);y:Math.floor(index/lowerChoices.columns)*25
                        visible:Packing.complete(parent.y+y,height,lowerView.contentY,lowerView.height)
                    }
                }
            }
            Item{
                id:secondRow
                objectName:"soulPane6SecondRow"
                y:Math.max(lowerGrid.height,lowerChoices.y+lowerChoices.height)+4;width:lowerView.width
                readonly property real solitaryCell:Math.min(18,Math.max(16,(width-2)/2))
                readonly property real clusterWidth:Math.max(0,width-solitaryCell-2)
                readonly property var fit:Packing.packing(8,clusterWidth+6,lowerHost.plan(lowerView.width,lowerView.height).clusterHeight,false,8)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:Math.max(solitaryCell,fit?fit.height:0)+4
                ActionButton{
                    objectName:"soulPane6SecondLeft"
                    x:0;y:5;width:secondRow.solitaryCell;height:width
                    visible:width>=16&&Packing.complete(secondRow.y+y,height,lowerView.contentY,lowerView.height)
                    label:"";showLabel:false;accentColor:Colors.white
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Unassigned Pane 6 second-row left button"
                }
                Repeater{
                    model:8
                    ActionButton{
                        required property int index
                        objectName:"soulPane6SecondRight_"+(index+1)
                        width:secondRow.cell;height:width
                        x:secondRow.width-(secondRow.columns*(width+2)-2)+(index%secondRow.columns)*(width+2)
                        y:5+Math.floor(index/secondRow.columns)*(height+2)
                        visible:width>=16&&Packing.complete(secondRow.y+y,height,lowerView.contentY,lowerView.height)
                        label:index===0?"+":index===1?"−":index===2?"▰":"";showLabel:index<3;accentColor:Colors.white
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        Accessible.name:index===0?"Create layer":index===1?"Delete selected layer":index===2?"Create folder":"Unassigned Pane 6 second-row right button "+(index+1)
                        onLeftClicked:{if(index===0)root.viewport?.doc.addLayer();else if(index===1)root.requestDelete();else if(index===2)root.viewport?.doc.createFolder();}
                    }
                }
            }
        }
        NeonScrollBar{
            objectName:"soulPane6LowerScrollbar";flickable:lowerHost.gutter?lowerView:null;geometryHost:lowerHost
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
        }
    }
    Controls.Popup{
        id:deleteDialog;width:190;height:100;x:Math.max(0,root.width-width);y:34
        background:Rectangle{color:Colors.dark;border.width:1;border.color:Colors.rose}
        Column{anchors.fill:parent;spacing:4
            GohuText{text:"DELETE "+(root.deleteCandidate?.name??"");color:Colors.yellow;font.pixelSize:10;width:parent.width;height:20;elide:Text.ElideRight}
            GohuText{text:"Undo available this session";color:Colors.white;font.pixelSize:9;width:parent.width;height:18}
            Row{width:parent.width;spacing:3
                ModeButton{objectName:"soulConfirmDeleteLayer";width:(parent.width-3)/2;height:22;textOnly:true;labelText:"DELETE";onTriggered:{const q=root.deleteCandidate;if(q&&root.board?.id===q.boardId&&root.selectedLayer?.id===q.id&&root.viewport.doc.deleteLayer(q.id,true)){deleteDialog.close();root.deleteCandidate=null;root.viewport.forceActiveFocus();}}}
                ModeButton{objectName:"soulCancelDeleteLayer";width:(parent.width-3)/2;height:22;textOnly:true;labelText:"CANCEL";onTriggered:{deleteDialog.close();root.deleteCandidate=null;}}
            }
        }
    }
    Item{
        id:listHost
        objectName:"soulPane6ListHost"
        anchors.top:lowerHost.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        visible:height>=12;clip:true
        readonly property string mode:root.draft.pane6ListScrollbarMode
        readonly property bool overflow:list.contentHeight>list.height+.1
        readonly property bool reserve:mode!=="overflow"||overflow
        ListView{
            id:list
            objectName:"soulPane6List"
            anchors.fill:parent;anchors.rightMargin:listHost.reserve?listBar.reservedExtent:0
            clip:true;spacing:2;boundsBehavior:Flickable.StopAtBounds
            interactive:listHost.overflow
            model:root.rows
            delegate:Loader{
                id:rowLoader
                required property var modelData
                required property int index
                objectName:"soulPane6ListItem_"+(index+1)
                width:list.width;height:item?.implicitHeight??28
                sourceComponent:modelData.kind==="folder"?folderRow:layerRow
                Component{
                    id:folderRow
                    Item{
                        id:folderEntry;implicitHeight:28
                        property alias folderContextMenu:folderMenu
                        readonly property var folder:rowLoader.modelData
                        readonly property real indent:Math.min(width*.20,(folder.depth??0)*6)
                        ModeButton{objectName:"soulFolderExpand_"+folderEntry.folder.id;x:folderEntry.indent;width:18;height:parent.height;textOnly:true;labelText:folderEntry.folder.collapsed?"▸":"▾";onTriggered:root.viewport.doc.toggleFolder(folderEntry.folder.id)}
                        ModeButton{objectName:"soulFolderEntry_"+folderEntry.folder.id;property alias contextMenu:folderMenu;x:folderEntry.indent+20;width:Math.max(0,parent.width-x);height:parent.height;textOnly:true;labelText:"▰ "+folderEntry.folder.name;labelMaximumWidth:width-2;selected:root.board?.selectedFolderId===folderEntry.folder.id;onTriggered:root.viewport.doc.selectFolder(folderEntry.folder.id)}
                        MouseArea{anchors.fill:parent;acceptedButtons:Qt.RightButton;onPressed:folderMenu.popup()}
                        Controls.Menu{id:folderMenu;Controls.MenuItem{objectName:"soulFolderMoveLayer_"+folderEntry.folder.id;text:"Move active layer here";enabled:!!root.selectedLayer&&!root.selectedLayer.locked;onTriggered:root.viewport.doc.moveLayerToFolder(root.selectedLayer.id,folderEntry.folder.id)}}
                    }
                }
                Component{
                id:layerRow
                Item{
                id:entry
                readonly property var modelData:rowLoader.modelData
                readonly property int index:rowLoader.index
                implicitHeight:width<100?48:28
                readonly property real indent:Math.min(width*.16,(modelData.depth??0)*5)
                readonly property real small:Math.min(16,Math.max(8,(width-indent)*.22))
                readonly property bool chosen:root.selectedLayer?.id===modelData.id
                readonly property var tag:root.viewport?.doc.layerTag(root.board,modelData)
                readonly property bool tagged:tag?.id!=="none"
                readonly property color tagColor:tagged?tag.hex:Colors.rose
                readonly property real tagLuma:tagColor.r*.299+tagColor.g*.587+tagColor.b*.114
                readonly property color tagInk:tagged&&tagLuma>.52?Colors.black:Colors.white
                readonly property color tagIdleInk:tagLuma<.16?Colors.white:tagLuma<.36?Qt.lighter(tagColor,2.5):tagColor
                Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:entry.chosen?Colors.magenta:Colors.rose;opacity:.75;z:3}
                Rectangle{x:entry.indent;width:entry.small*2;height:parent.height;color:"transparent";border.width:entry.tagged?1:0;border.color:entry.tagColor;z:4}
                Rectangle{x:entry.indent+entry.small;width:1;height:parent.height;color:entry.tagColor;opacity:.75;z:3}
                Rectangle{x:entry.indent+entry.small*2;width:1;height:parent.height;color:Colors.rose;opacity:.75;z:3}
                ModeButton{
                    objectName:"soulLayerVisibility_"+entry.modelData.id
                    x:entry.indent;width:entry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:10;labelText:entry.modelData.visible?"◉":"○"
                    selected:entry.modelData.visible
                    idlePrimaryColor:entry.tagged?entry.tagIdleInk:Colors.cyan
                    idleFillColor:entry.tagged?Qt.tint(Colors.black,Qt.alpha(entry.tagColor,.24)):Colors.black
                    labelMaximumWidth:width-2
                    Accessible.name:(entry.modelData.visible?"Hide ":"Show ")+entry.modelData.name
                    onTriggered:root.viewport?.doc.setLayerVisible(entry.modelData.id,!entry.modelData.visible)
                }
                ModeButton{
                    id:activeLayerButton
                    objectName:"soulLayerActive_"+entry.modelData.id
                    property alias contextMenu:layerLockMenu
                    x:entry.indent+entry.small;width:entry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:entry.modelData.locked?"":entry.chosen?(width>=22?"⌯✎﹏":"✎﹏"):"○";labelMaximumWidth:width-2
                    customArtwork:entry.chosen&&!entry.modelData.locked;customPrimaryGlowSource:activeEditIcon
                    // AppControlW controlModeIconRight: same mirrored RUN symbol, one trailing line removed.
                    GohuText{id:activeEditIcon;visible:activeLayerButton.customArtwork;anchors.centerIn:parent;text:activeLayerButton.labelText;color:activeLayerButton.primaryColor;font.pixelSize:11;scale:Math.min(1,Math.max(0,(activeLayerButton.width-1)/Math.max(1,implicitWidth)));transform:Scale{origin.x:activeEditIcon.width/2;origin.y:activeEditIcon.height/2;xScale:-1}}
                    idlePrimaryColor:entry.tagged?entry.tagIdleInk:Colors.cyan
                    idleFillColor:entry.tagged?Qt.tint(Colors.black,Qt.alpha(entry.tagColor,.24)):Colors.black
                    Accessible.name:(entry.modelData.locked?"Locked layer ":entry.chosen?"Active layer ":"Select layer ")+entry.modelData.name
                    onTriggered:root.viewport?.doc.selectLayer(entry.modelData.id)
                }
                ModeButton{
                    id:layerEntry
                    objectName:"soulLayerEntry_"+entry.modelData.id
                    x:entry.indent+entry.small*2+1;width:Math.max(0,parent.width-x);height:parent.height
                    textOnly:true;customArtwork:true;labelText:"";bordered:false
                    selected:entry.chosen
                    Accessible.name:entry.modelData.name+" "+entry.modelData.opacity+" percent"
                    doubleClickEnabled:true
                    onTriggered:root.viewport?.doc.selectLayer(entry.modelData.id)
                    onWheel:e=>{const delta=e.angleDelta.y||e.pixelDelta.y;if(delta)root.viewport?.doc.setLayerOpacity(entry.modelData.id,entry.modelData.opacity+(delta>0?1:-1));e.accepted=true;}
                    onDoubleTriggered:{root.viewport?.doc.selectLayer(entry.modelData.id);renameInput.text=entry.modelData.name;root.editingLayer=entry.modelData.id;Qt.callLater(()=>{renameInput.forceActiveFocus();renameInput.selectAll();});}
                    readonly property bool compact:entry.width<100
                    readonly property real thumbnailSize:Math.max(0,Math.min(24,compact?width-8:height-4))
                    Rectangle{objectName:"soulLayerTagSwatch_"+entry.modelData.id;x:2;y:2;width:5;height:5;color:entry.tagged?entry.tagColor:"transparent";border.width:1;border.color:Colors.white;visible:entry.tagged}
                    SoulLayerThumbnail{objectName:"soulLayerThumb_"+entry.modelData.id;x:entry.tagged?8:2;y:2;width:layerEntry.thumbnailSize;height:width;board:root.board;layerRecord:entry.modelData;stars:root.viewport?.guideStars??[];prefix:"soulLayerThumb_"+entry.modelData.id}
                    Column{
                        x:layerEntry.compact?2:layerEntry.thumbnailSize+(entry.tagged?10:4);y:layerEntry.compact?layerEntry.thumbnailSize+2:2;width:Math.max(0,parent.width-x-2);height:Math.max(0,parent.height-y-2);spacing:0
                        GohuText{
                            objectName:"soulLayerOpacity_"+entry.modelData.id
                            width:parent.width;height:11;text:entry.modelData.opacity+"% "+root.viewport.doc.layerType(entry.modelData);font.pixelSize:8;color:layerEntry.primaryColor;elide:Text.ElideRight
                        }
                        GohuText{width:parent.width;height:11;text:root.editingLayer===entry.modelData.id?"":entry.modelData.name;font.pixelSize:9;color:layerEntry.primaryColor;elide:Text.ElideRight}
                    }
                }
                MouseArea{anchors.fill:parent;z:5;acceptedButtons:Qt.RightButton;onPressed:layerLockMenu.popup()}
                Controls.Menu{id:layerLockMenu;objectName:"soulLayerLockMenu_"+entry.modelData.id;Controls.MenuItem{objectName:"soulLayerLockAction_"+entry.modelData.id;text:entry.modelData.locked?"Unlock layer":"Lock layer";onTriggered:root.viewport?.doc.setLayerLocked(entry.modelData.id,!entry.modelData.locked)}
                Controls.MenuItem{text:"Move to root";enabled:!!entry.modelData.folderId&&!entry.modelData.locked;onTriggered:root.viewport.doc.moveLayerToFolder(entry.modelData.id,"")}}
                TextInput{
                    id:renameInput
                    objectName:"soulLayerRename_"+entry.modelData.id
                    x:layerEntry.x+(layerEntry.compact?2:layerEntry.thumbnailSize+(entry.tagged?10:4));y:layerEntry.compact?layerEntry.thumbnailSize+13:13;width:Math.max(0,entry.width-x-2);height:13
                    visible:root.editingLayer===entry.modelData.id
                    color:layerEntry.primaryColor;font.pixelSize:9;clip:true;selectByMouse:true;maximumLength:48
                    function commit(){if(root.viewport?.doc.renameLayer(entry.modelData.id,text)){root.editingLayer="";return true;}return false;}
                    function cancel(){root.editingLayer="";}
                    Keys.onReturnPressed:e=>{commit();e.accepted=true;}
                    Keys.onEnterPressed:e=>{commit();e.accepted=true;}
                    Keys.onEscapePressed:e=>{cancel();e.accepted=true;}
                    onActiveFocusChanged:if(!activeFocus&&visible)cancel()
                }
                }
                }
            }
        }
        NeonScrollBar{
            id:listBar
            objectName:"soulPane6ListScrollbar"
            flickable:list;geometryHost:listHost;accountForContentOrigin:true
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose
            railGlowEnabled:false;handleGlowEnabled:false
            visibilityMode:listHost.mode==="fade"?"reveal":"persistent"
            revealMode:"combined"
            visible:listHost.mode!=="overflow"||listHost.overflow
        }
    }
}
