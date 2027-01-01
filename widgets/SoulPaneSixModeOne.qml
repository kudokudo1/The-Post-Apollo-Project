import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulToolPacking.js" as Packing
import "SoulTransparencyPaint.js" as Guide
import "SoulBlendPolicy.js" as Blend
import "SoulShortcutPolicy.js" as Shortcut
import "SoulLayerKindFilter.js" as KindFilter
import "CreationStationPickerIcons.js" as PickerIcons

// Independent neutral settings for Pane 6 / Mode 1. No artwork or audio writes.
Item{
    id:root
    objectName:"soulPane6ModeOne"
    required property var draft
    property var viewport:null
    readonly property var board:viewport?.doc.selectedBoard??null
    readonly property var linkPlan:viewport?.doc.linkPlan()??({ok:false,reason:"Select artwork layers"})
    readonly property var referencePlan:viewport?.doc.referencePlan()??({ok:false,reason:"Select artwork layers"})
    readonly property int guideOpacity:Guide.coverage(board?.guideOpacity)
    readonly property var layers:viewport?.doc.layerList(board)??[]
    readonly property var rows:viewport?.doc.layerRows(board)??[]
    // Session-local list projection only; never feed this to the renderer,
    // layer owner, history, export, shortcut traversal or stacking operations.
    property var kindFilters:[]
    readonly property bool kindFiltering:kindFilters.length>0
    readonly property var kindProjection:KindFilter.project(rows,layers,owner?.folders(board)??[],
        l=>owner.layerType(l),kindFilters,[selectedFolder?.id??selectedLayer?.id??"",...(owner?.rowSelectionIds??[])])
    readonly property var displayRows:kindProjection.rows
    function kindContext(row){return kindProjection.context.includes(row.id);}
    function toggleKind(id){if(dragLayer||editingLayer!=="")return false;kindFilters=KindFilter.toggle(kindFilters,id);return true;}
    function filterFit(w){return Packing.packing(6,w,0,true,6,0,true);}
    function fillFilterPlan(w){
        // Keep a usable Fill track and at least three native filter targets
        // beside each other. The shared packing may wrap the filter buttons
        // within that band before the entire Fill control gets its own row.
        const inline=w>=144, fw=inline?Math.min(119,w-88):w;
        const fillWidth=Math.min(119,inline?w-fw-2:w), fillHeight=fillWidth>=86?24:38;
        const filterHeight=filterFit(fw)?.height??0;
        return {inline,filterWidth:fw,fillWidth,fillHeight,filterHeight,
            height:inline?Math.max(fillHeight,filterHeight):fillHeight+2+filterHeight};
    }
    function filterHeight(w){return fillFilterPlan(w).height;}
    property alias deleteCandidate:deleteDialog.candidate
    property alias layerDeletePopup:deleteDialog
    readonly property bool layerStyleOpen:styleDialog.visible
    SoulLayerStyleDialog{id:styleDialog;owner:root.owner;x:Math.min(0,root.width-width);y:30}
    property alias layerPropertiesPopup:propertiesDialog
    SoulLayerPropertiesDialog{
        id:propertiesDialog;owner:root.owner;x:Math.min(0,root.width-width);y:30
        onStyleRequested:(boardId,layerId)=>{const b=root.board,l=root.layers.find(v=>v.id===layerId);if(b?.id===boardId&&l)styleDialog.edit(b,l);}
        onMaskRequested:(boardId,layerId)=>{if(root.board?.id===boardId&&!root.owner.maskEditing&&root.owner.selectLayer(layerId))root.owner.toggleLayerMask();}
    }
    property alias halftonePopup:halftoneDialog
    SoulHalftoneDialog{id:halftoneDialog;owner:root.owner;x:Math.min(0,root.width-width);y:30}
    SoulAdjustmentDialog{id:adjustmentDialog;owner:root.owner;x:Math.min(0,root.width-width);y:30}
    function openAdjustment(id,create){if(!owner?.selectLayer(id))return false;if(create&&!owner.addAdjustmentLayer())return false;const b=owner.selectedBoard,l=owner.selectedLayer(b);Qt.callLater(()=>{if(owner.selectedBoard?.id===b.id&&owner.selectedLayer(owner.selectedBoard)?.id===l.id)adjustmentDialog.edit(b,l);});return true;}
    property bool listPanHeld:false
    property var dragLayer:null
    property var dropLayer:null
    property Item addDropTarget:null
    function startLayerDrag(id,duplicate=false){if(printLayer||kindFiltering)return false;const l=layers.find(v=>v.id===id),f=owner.folders(board).find(v=>v.id===id);if(!(l||f)||l&&owner.layerLocked(board,l)||f&&owner.folderLocked(board,id))return false;dragLayer={boardId:board.id,id:id,duplicate:duplicate,folder:!!f};dropLayer=null;return true;}
    function updateLayerDrag(point){
        dropLayer=null;if(kindFiltering||!dragLayer||dragLayer.boardId!==board?.id)return;
        if(addDropTarget?.visible&&addDropTarget.available){const p=list.mapToItem(addDropTarget,point.x,point.y);if(p.x>=0&&p.y>=0&&p.x<addDropTarget.width&&p.y<addDropTarget.height){if(owner.duplicateRowPlan(board,dragLayer.id).ok)dropLayer={add:true};return;}}
        if(dragLayer.folder&&!dragLayer.duplicate||point.x<0||point.x>list.width||point.y<0||point.y>list.height)return;
        const fy=list.footerItem?.y??Infinity;if(point.y+list.contentY>=fy&&point.y+list.contentY<fy+(list.footerItem?.height??0)-list.spacing)return;
        const item=list.itemAt(point.x,point.y+list.contentY);
        if(!item){const end=list.originY+list.contentHeight-(list.footerItem?.height??0);if(point.y+list.contentY>=end-1)dropLayer={folderId:"",anchorId:"",after:false,y:Math.max(0,Math.min(list.height-3,end-list.contentY-2)),height:3};}
        else {
            const row=item.modelData,at=point.y+list.contentY-item.y;if(row.id===dragLayer.id)return;
            const y=item.y-list.contentY;
            if(row.kind==="folder"){
                if(owner.folderLocked(board,row.id))return;
                dropLayer={folderId:row.id,anchorId:"",after:true,y:y,height:item.height};
            }else{
                const parent=row.folderId??"";if(owner.folderLocked(board,parent))return;
                const below=at>=item.height/2;
                dropLayer={folderId:parent,anchorId:row.id,after:!below,y:Math.max(0,Math.min(list.height-3,y+(below?item.height-2:0))),height:3};
            }
        }
        if(dragLayer.duplicate&&dropLayer&&!owner.duplicateRowPlan(board,dragLayer.id,dropLayer).ok)dropLayer=null;
    }
    function cancelLayerDrag(){dragLayer=null;dropLayer=null;}
    function commitLayerDrag(){const drag=dragLayer,drop=dropLayer;cancelLayerDrag();return !kindFiltering&&!!drag&&!!drop&&drag.boardId===board?.id&&(drop.add?owner.duplicateRow(drag.id):drag.duplicate?owner.duplicateRow(drag.id,drop):owner.moveLayerAt(drag.id,drop.folderId,drop.anchorId,drop.after));}

    // Only a deliberate layer/folder selection gives the list Delete ownership.
    function focusLayerList(){list.forceActiveFocus(Qt.MouseFocusReason);}
    // Selection may retire a filtered context delegate synchronously. Finish
    // the established selection/focus route from the stable pane, not the
    // disappearing delegate's QML context.
    function selectListRow(kind,id,mode="choose"){
        const doc=owner;if(!doc)return false;
        if(mode==="range"||mode==="range-add"){const ok=doc.selectRowRange(id,displayRows.map(v=>v.id),mode==="range-add");focusLayerList();return ok;}
        const ok=kind==="folder"
            ?(mode==="choose"?doc.chooseFolderRow(id):mode==="add"?doc.addRowToSelection(id):doc.toggleRowSelection(id))
            :(mode==="choose"?doc.chooseLayerRow(id):mode==="add"?doc.addLayerToSelection(id):doc.toggleLayerMerge(id));
        focusLayerList();return ok;
    }
    function beginFolderRename(id){if(!owner?.selectFolder(id))return false;editingLayer=id;return true;}
    function openHalftone(id){if(!owner?.selectLayer(id))return false;halftoneDialog.edit(owner.selectedBoard,owner.selectedLayer(owner.selectedBoard));return true;}
    function editMaskForRow(id){if(!owner?.selectLayer(id))return false;if(!owner.maskEditing)owner.toggleLayerMask();return true;}
    function mergeBelowForRow(id){if(!owner?.selectLayer(id))return false;return viewport.mergeLayers("below");}
    function requestDelete(){return deleteAvailable&&deleteDialog.requestSelected();}
    function confirmDelete(){return deleteDialog.confirm();}

    // Arm the exact local layer revision or exact folder membership.
    // Existing keyboard confirmation remains a separate route; print
    // actions wait for the actual validated and applied compositor receipt.
    property var burnCandidate:null
    property var printBurnPending:null
    readonly property string layerBurnKey:deleteAvailable&&board?
        JSON.stringify([board.id,selectedFolder?"folder":"layer",(selectedFolder??selectedLayer)?.id,owner.editSequence]):""
    function armLayerBurn(key){
        burnCandidate=null;
        if(!deleteAvailable||key!==layerBurnKey)return;
        const f=selectedFolder,l=selectedLayer;
        burnCandidate={key:key,board:board,target:f??l,kind:f?"folder":"layer",
            signature:f?owner.folderDeleteSignature(folderDelete):""};
    }
    function commitLayerBurn(button,key,token){
        const q=burnCandidate;burnCandidate=null;
        const valid=q&&q.key===key&&key===layerBurnKey&&deleteAvailable&&board===q.board
            &&(selectedFolder??selectedLayer)===q.target;
        if(valid&&printLayer){
            const expected=owner.printSerial+1;printBurnPending={serial:expected,button:button,key:key,token:token};
            if(!owner.deleteLayer(q.target.id,true)&&printBurnPending){printBurnPending=null;button.finishBurn(key,token,false,owner.notice||"PRINT STACK REFUSED");}
            return;
        }
        const ok=!!valid&&(q.kind==="folder"
            ? owner.deleteFolder(q.target.id,true,q.signature):owner.deleteLayer(q.target.id,true));
        button.finishBurn(key,token,ok,ok?"":owner?.notice||"LAYER CHANGED OR LOCKED");
        if(ok)viewport.forceActiveFocus();
    }
    Connections{target:root.owner;function onPrintStackResolved(serial,ok,reason){
        const p=root.printBurnPending;if(!p||p.serial!==serial)return;root.printBurnPending=null;
        if(p.button)p.button.finishBurn(p.key,p.token,ok,reason);if(ok)root.viewport.forceActiveFocus();
    }}
    readonly property var selectedLayer:viewport?.doc.selectedLayer(board)??null
    readonly property var selectedFolder:viewport?.doc.selectedFolder(board)??null
    readonly property int currentOpacity:selectedFolder?(selectedFolder.opacity??100):selectedLayer?(selectedLayer.opacity??100):100
    readonly property int currentFill:selectedLayer?.fill??100
    readonly property bool fillTargetAvailable:!selectedFolder&&!actionBusy&&(owner?.canSetLayerFill(selectedLayer)??false)
    readonly property bool printLayer:!!root.owner?.printMark(board)
    readonly property bool opacityTargetAvailable:!!(selectedFolder||selectedLayer)&&!targetLocked&&!actionBusy
    readonly property bool targetLocked:selectedFolder?viewport.doc.folderLocked(board,selectedFolder.id):selectedLayer?viewport.doc.layerLocked(board,selectedLayer):false
    readonly property var owner:viewport?.doc??null
    readonly property bool actionBusy:!!owner&&(!!owner.pendingPrintStack||!!owner.pendingPrint||!!owner.pendingStroke||!!owner.pendingRaster||!!owner.pendingGradient||!!owner.pendingBlend||!!owner.transformDraft||!!viewport?.mergeJob)
    readonly property var duplicatePlan:owner?.duplicateRowPlan(board)??{ok:false,reason:"No active canvas"}
    readonly property bool duplicateAvailable:!actionBusy&&!printLayer&&duplicatePlan.ok
    readonly property bool addAvailable:!!owner&&!actionBusy&&owner.canCreateArtworkLayer()
    readonly property bool folderAvailable:!!owner&&!actionBusy&&owner.canCreateArtworkFolder()
    readonly property bool layerEditable:!!selectedLayer&&!targetLocked&&!actionBusy
    readonly property bool paintLayerEditable:layerEditable&&!printLayer&&!root.owner.adjustmentLayer(selectedLayer)&&!root.owner.isGuideLayer(selectedLayer)
    readonly property bool clipAvailable:layerEditable&&!printLayer&&!root.owner.isGuideLayer(selectedLayer)&&(!!selectedLayer.clipBaseId||!!owner.layerClipTarget(board,selectedLayer))
    readonly property bool maskAvailable:!actionBusy&&!targetLocked&&!printLayer&&(!!selectedFolder||layerEditable&&!root.owner.isGuideLayer(selectedLayer))
    readonly property bool lockAvailable:!!owner&&owner.canToggleArtworkLock(board,selectedLayer,selectedFolder)
    readonly property var transferPlan:owner?.mergePlan("transfer")??{ok:false,reason:"NO ARTWORK"}
    readonly property var combinePlan:owner?.mergePlan("below")??{ok:false,reason:"NO ARTWORK"}
    readonly property var folderDelete:selectedFolder?owner.folderDeletePlan(selectedFolder.id):{ok:false,reason:"Select a folder"}
    readonly property bool deleteAvailable:!actionBusy&&(!printLayer||layers.length>1)&&(selectedFolder?folderDelete.ok:!!selectedLayer&&!targetLocked&&!owner.isAnimationCel(board,selectedLayer.id)&&owner.perspectiveDeleteAvailable(board,selectedLayer))
    readonly property var tags:viewport?.doc.tagList(board)??[]
    readonly property string selectedTag:selectedLayer?.tagId??"none"
    property string editingLayer:""
    function setOpacity(value){if(!opacityTargetAvailable)return false;return selectedFolder?viewport.doc.setFolderOpacity(selectedFolder.id,value):viewport.doc.setLayerOpacity(selectedLayer.id,value); }
    clip:true
    component Choice:SoulCanvasCombo{
        id:choice
        required property int choiceIndex
        objectName:"soulPane6Choice_"+(choiceIndex+1)
        model:["1","2","3"]
        currentIndex:root.draft.pane6Choices[choiceIndex]-1
        font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
        Accessible.name:"Pane 6 choice "+(choiceIndex+1)
        onActivated:index=>root.draft.setPane6Choice(choiceIndex,index+1)
        indicatorWidth:8;minimumPopupWidth:64;optionPrefix:objectName+"Option_";optionIndexOffset:1
    }
    // Match the native Post Apollo dropdown chassis; retain Menu keyboard,
    // press/cancel/dismiss semantics and the real existing layer actions.
    component LayerMenuAction:Controls.MenuItem{
        id:menuAction
        implicitHeight:24
        property bool settingsArtwork:false
        leftPadding:5;rightPadding:5;topPadding:0;bottomPadding:0
        hoverEnabled:true
        contentItem:Item{
            PrismTextGlow{labelItem:ink;strength:.3;solidColorEnabled:true;solidColor:ink.color}
            Loader{active:menuAction.settingsArtwork;visible:active;anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:Math.max(1,Math.min(18,parent.height-4));height:width;sourceComponent:SettingsControlArtwork{hoverInk:menuAction.highlighted}}
            GohuText{id:ink;anchors.fill:parent;anchors.leftMargin:menuAction.settingsArtwork?22:0;text:menuAction.text;color:menuAction.settingsArtwork?Colors.white:menuAction.down?Colors.black:menuAction.highlighted?Colors.yellow:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        }
        background:Rectangle{
            color:menuAction.down?Colors.magenta:menuAction.highlighted?Qt.tint(Colors.dark,Qt.rgba(Colors.yellow.r,Colors.yellow.g,Colors.yellow.b,.17)):Colors.dark
            border.width:menuAction.highlighted?1:0;border.color:menuAction.settingsArtwork&&!menuAction.down?Colors.orange:Colors.yellow
            ModeButtonCloseHalo{visible:menuAction.settingsArtwork;hovered:menuAction.highlighted&&!menuAction.down;pressed:menuAction.down;color:menuAction.down?Colors.magenta:Colors.orange}
        }
    }
    readonly property bool inlineOpacity:body.width>=140
    readonly property real tagChoiceWidth:inlineOpacity?24:Math.min(24,Math.floor(Math.max(0,body.width-2)*.40))
    readonly property real blendChoiceWidth:inlineOpacity?Math.min(66,Math.max(48,Math.floor(body.width*.33))):Math.max(0,body.width-tagChoiceWidth-2)
    // First reserve the complete upper and lower control bands. The list
    // absorbs the available panel length; only when even the fixed bands
    // and a minimal row viewport cannot fit does the whole body scroll.
    function minimumBodyHeight(w){
        const header=w>=140?24:52;
        const bottom=Packing.packing(8,w,0,true,8)?.height??10;
        return header+4+filterHeight(w)+lowerHost.plan(w,0).natural+2+28+bottom;
    }
    readonly property bool bodyOverflow:height<minimumBodyHeight(width)
    Flickable{
        id:bodyScroll;objectName:"soulPane6BodyViewport"
        anchors.fill:parent;anchors.rightMargin:root.bodyOverflow&&root.width>=55?bodyBar.reservedExtent:0
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:Math.max(height,root.minimumBodyHeight(width));interactive:root.bodyOverflow
        onHeightChanged:contentY=Math.max(0,Math.min(contentY,contentHeight-height))
        onContentHeightChanged:contentY=Math.max(0,Math.min(contentY,contentHeight-height))
        onInteractiveChanged:if(!interactive)contentY=0
        Item{
            id:body;width:bodyScroll.width;height:bodyScroll.contentHeight
    Row{
        id:choiceRow
        anchors.top:parent.top;anchors.left:parent.left
        width:root.inlineOpacity?root.tagChoiceWidth+root.blendChoiceWidth+spacing:body.width
        height:24;spacing:2
        visible:body.width>=30&&body.height>=24
        SoulCanvasCombo{
            id:tagChoice;objectName:"soulPane6Choice_1"
            property alias customTagPopup:customTag
            width:root.tagChoiceWidth;height:choiceRow.height
            model:root.tags.concat([{id:"new",name:"+ Custom tag",hex:"transparent"}]);textRole:"name"
            currentIndex:Math.max(0,root.tags.findIndex(t=>t.id===root.selectedTag));enabled:root.layerEditable;opacity:enabled?1:.34
            Accessible.name:"Layer color tag";font.pixelSize:9;leftPadding:2;rightPadding:8
            indicatorWidth:8;minimumPopupWidth:145;optionPrefix:"soulLayerTagOption_";optionIdRole:"id"
            squareSwatches:true;starGroups:model.map(t=>[t.hex])
            contentItem:Rectangle{color:"transparent";Rectangle{anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:8;height:8;color:root.tags[tagChoice.currentIndex]?.hex??"transparent";border.width:1;border.color:Colors.white}GohuText{anchors.left:parent.left;anchors.leftMargin:10;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;text:tagChoice.displayText;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}}
            onActivated:index=>{const item=model[index];if(item?.id==="new"){tagName.text="";tagHex.text=root.draft.colorDraft.selectedHex;Qt.callLater(()=>{tagChoice.currentIndex=Math.max(0,root.tags.findIndex(t=>t.id===root.selectedTag));customTag.open();});}else if(item)root.viewport.doc.setLayerTag(root.selectedLayer.id,item.id);}
        }
        SoulCanvasCombo{
            id:blendChoice;objectName:"soulPane6Choice_2"
            width:root.blendChoiceWidth;height:choiceRow.height
            model:root.selectedFolder?Blend.folderModes:Blend.modes;textRole:"label";currentIndex:Math.max(0,model.findIndex(m=>m.id===(root.selectedFolder?.blendMode??root.selectedLayer?.blendMode??"normal")))
            enabled:!!(root.selectedFolder||root.selectedLayer)&&!root.targetLocked&&!root.actionBusy&&!root.printLayer&&(!!root.selectedFolder||!root.owner.adjustmentLayer(root.selectedLayer)&&!root.owner.isGuideLayer(root.selectedLayer));opacity:enabled?1:.34;Accessible.name:root.selectedFolder?"Folder blend mode":"Layer blend mode"
            font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
            indicatorWidth:8;minimumPopupWidth:145;optionPrefix:"soulBlendOption_";optionIdRole:"id"
            onActivated:index=>{if(!(root.selectedFolder?root.viewport.doc.setFolderBlend(root.selectedFolder.id,model[index].id):root.viewport.doc.setLayerBlend(root.selectedLayer.id,model[index].id)))Qt.callLater(()=>blendChoice.currentIndex=Math.max(0,blendChoice.model.findIndex(m=>m.id===(root.selectedFolder?.blendMode??root.selectedLayer?.blendMode??"normal"))));}
        }
    }
    Controls.Popup{
        id:customTag;parent:root;objectName:"soulCustomLayerTagPopup";width:170;height:114
        x:Math.max(0,Math.min(root.width-width,tagChoice.x));y:Math.max(0,tagChoice.mapToItem(root,0,tagChoice.height).y+2)
        background:Rectangle{color:Colors.dark;border.width:1;border.color:Colors.rose}
        Column{anchors.fill:parent;spacing:3
            GohuText{text:"NEW COLOR TAG";color:Colors.yellow;font.pixelSize:10;width:parent.width;height:16}
            ApolloTextInput{id:tagName;objectName:"soulCustomLayerTagName";width:parent.width;height:22;maximumLength:48;color:Colors.white;selectByMouse:true;font.pixelSize:10;Rectangle{anchors.fill:parent;z:-1;color:Colors.black;border.width:1;border.color:Colors.rose}}
            ApolloTextInput{id:tagHex;objectName:"soulCustomLayerTagHex";width:parent.width;height:22;maximumLength:7;color:Colors.white;selectByMouse:true;font.pixelSize:10;Rectangle{anchors.fill:parent;z:-1;color:/^#[0-9a-fA-F]{6}$/.test(tagHex.text)?tagHex.text:Colors.black;border.width:1;border.color:Colors.rose;opacity:.35}}
            ModeButton{objectName:"soulCustomLayerTagSave";width:parent.width;height:22;textOnly:true;labelText:"SAVE TAG";onTriggered:if(root.viewport.doc.createLayerTag(tagName.text,tagHex.text))customTag.close()}
        }
    }
    // Both layer percentage faders use the same actual guide paint, hardware
    // and rails. Fill's value owner still changes pigment only.
    component LayerPercentGuideTrack:Canvas{
                    id:guideTrack
                    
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
                        // Exact existing guide-to-gray legend, on the shared STEP groove.
                        const span=Math.max(100,width),oy=mode&&mode.mode!=="checker"?(span-height)/2:0;
                        Guide.paintTrack(ctx,width,height,.40,seed,mode,stars,0,oy,span,span,6);
                    }

    }
    Component{id:opacityGuidePaint;LayerPercentGuideTrack{objectName:"soulPane6OpacityGuideTrack"}}
    Component{id:fillGuidePaint;LayerPercentGuideTrack{objectName:"soulPane6FillGuideTrack"}}
    Item{
        id:opacityRow
        x:root.inlineOpacity?choiceRow.width+2:0;y:root.inlineOpacity?0:choiceRow.height+4
        // Keep the actual fader compact rather than consuming the entire
        // residual rail width at every resize.
        width:Math.max(0,Math.min(119,body.width-x))
        height:24;visible:choiceRow.visible&&body.height>=y+height
        SelectorSlider{
            id:opacitySlider
            objectName:"soulPane6OpacitySlider"
            anchors.left:parent.left;anchors.right:readback.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
            height:22;visible:width>=12
            selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:0
            horizontalHandlePaintWidthScale:.45;showIndexReadout:false
            responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
            minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.currentOpacity
            enabledSlider:root.opacityTargetAvailable;opacity:enabledSlider?1:.34
            Accessible.name:root.selectedFolder?"Folder opacity":"Layer opacity"
            readonly property string targetKey:(root.board?.id??"")+"/"+(root.selectedFolder?.id??root.selectedLayer?.id??"")
            onTargetKeyChanged:if(stepGestureActive)cancelStepPreview()
            onValueRequested:value=>root.setOpacity(Math.round(value))
            horizontalTrackPaint:opacityGuidePaint
        }
        GohuText{
            id:readback
            objectName:"soulPane6OpacityReadback"
            anchors.right:arrows.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
            width:root.inlineOpacity?24:Math.min(24,Math.max(16,opacityRow.width*.32));height:parent.height
            text:root.selectedFolder||root.selectedLayer?root.currentOpacity+"%":"—";font.pixelSize:8;color:Colors.white;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
            WheelHandler{
                target:null;blocking:true;enabled:root.opacityTargetAvailable&&!opacitySlider.stepGestureActive
                onWheel:event=>{const delta=event.angleDelta.y||event.pixelDelta.y;if(delta)root.setOpacity(Math.max(0,Math.min(100,root.currentOpacity+(delta>0?1:-1))));event.accepted=!!delta;}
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
                    enabled:root.opacityTargetAvailable&&(index===0?root.currentOpacity<100:root.currentOpacity>0);opacity:enabled?1:.34;onTriggered:root.setOpacity(root.currentOpacity+(index===0?1:-1))
                }
            }
        }
    }
    Item{
        id:fillFilterBand
        objectName:"soulPane6FillFilterBand"
        anchors.top:opacityRow.bottom;anchors.topMargin:2;anchors.left:parent.left;anchors.right:parent.right
        readonly property var plan:root.fillFilterPlan(width)
        height:plan.height
        visible:opacityRow.visible&&height>0
        SoulLayerFillControl{
            id:fillControl;objectName:"soulPane6FillControl"
            x:0;y:fillFilterBand.plan.inline?(fillFilterBand.height-height)/2:0
            width:fillFilterBand.plan.fillWidth;visible:width>=20
            value:root.currentFill;available:root.fillTargetAvailable
            targetKey:(root.board?.id??"")+"/"+(root.selectedLayer?.id??"")
            trackPaint:fillGuidePaint
            onValueRequested:value=>{if(root.fillTargetAvailable)root.owner.setLayerFill(root.selectedLayer.id,value);}
        }
        Item{
            id:filterHost
            objectName:"soulLayerKindFilters"
            x:fillFilterBand.plan.inline?fillControl.width+2:0
            y:fillFilterBand.plan.inline?(parent.height-height)/2:fillFilterBand.plan.fillHeight+2
            width:fillFilterBand.plan.filterWidth
            readonly property var fit:root.filterFit(width)
            readonly property int columns:fit?.columns??1
            readonly property int cell:fit?.cell??0
            height:fit?.height??0
            visible:fillFilterBand.visible&&height>0
            Repeater{
                model:[{id:"all",label:"All layer types",detail:"Clear all type filters. Mixed artwork and guides are also shown in All."}].concat(KindFilter.choices)
                delegate:ActionButton{
                    id:kindButton
                    required property var modelData
                    required property int index
                    objectName:"soulLayerKindFilter_"+modelData.id
                    width:filterHost.cell;height:width
                    x:filterHost.width-3-(Math.min(filterHost.columns,6-Math.floor(index/filterHost.columns)*filterHost.columns)*(width+1)-1)+(index%filterHost.columns)*(width+1)
                    y:3+Math.floor(index/filterHost.columns)*(height+1)
                    label:modelData.id==="all"?"ALL":"";showLabel:modelData.id==="all";labelPixelSize:8;contentPadding:1
                    accentColor:Colors.white
                    selected:modelData.id==="all"?!root.kindFiltering:root.kindFilters.includes(modelData.id)
                    available:!!root.board&&!root.dragLayer&&root.editingLayer==="";interactive:available
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:modelData.label
                    Accessible.description:modelData.detail+". List only; selecting multiple types shows any match. Clear filters to reorder."
                    Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:500;Controls.ToolTip.text:Accessible.name+" // "+Accessible.description
                    contentGlowSource:modelData.id==="all"?labelItem:kindIcon
                    trackCustomGlowLocally:modelData.id!=="all"
                    SoulLayerKindIcon{
                        id:kindIcon;visible:kindButton.modelData.id!=="all";anchors.centerIn:parent
                        width:Math.max(0,Math.min(kindButton.artworkFaceWidth-2,16));height:width
                        kind:kindButton.modelData.id;ink:kindButton.foregroundColor
                    }
                    onLeftClicked:root.toggleKind(modelData.id)
                }
            }
        }
    
    }
    Item{
        id:lowerHost
        anchors.top:fillFilterBand.bottom;anchors.topMargin:2;anchors.left:parent.left;anchors.right:parent.right
        height:bodyMinimum
        visible:opacityRow.visible&&height>=16;clip:true
        readonly property int choiceCellMinimum:24
        readonly property int choiceGap:2
        readonly property int choiceMinimum:3*choiceCellMinimum+2*choiceGap
        readonly property int firstGroupWidth:116
        readonly property int sideThreshold:firstGroupWidth+choiceGap+choiceMinimum
        function actionPlan(w){
            const actions=Packing.packing(4,w,0,true,4);
            return {actions,actionY:0,natural:actions?.height??10,minimum:actions?actions.rows*18-2+10:10};
        }
        function plan(w,h){
            const side=w>=sideThreshold,firstW=side?firstGroupWidth:w,choiceW=side?w-firstW-choiceGap:w;
            const first=Packing.packing(5,firstW,0,true,5);
            const firstMin=first?first.rows*18-2+10:10,choice=25+(choiceW<choiceMinimum?5:0);
            const actions=actionPlan(w),actionsMin=actions.minimum;
            const minimum=(side?Math.max(firstMin,choice+4):firstMin+choice)+4+actionsMin;
            const natural=(side?Math.max(first?first.height:10,choice+4):(first?first.height:10)+choice)+4+actions.natural;
            const fraction=Math.max(0,Math.min(1,(h-minimum)/Math.max(1,natural-minimum)));
            return {minimum,natural,firstHeight:Math.floor(firstMin+((first?first.height:10)-firstMin)*fraction)};
        }
        readonly property real bodyMinimum:plan(width,0).natural
        readonly property bool scrollNeeded:bodyMinimum>height
        readonly property bool gutter:scrollNeeded&&width>=55
        Flickable{
            id:lowerView;objectName:"soulPane6LowerViewport"
            anchors.fill:parent;anchors.rightMargin:lowerHost.gutter?17:0
            clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            contentWidth:width;contentHeight:Math.max(height,upperActions.y+upperActions.height)
            interactive:contentHeight>height
            Item{
                id:lowerGrid
                readonly property bool sideBySide:lowerView.width>=lowerHost.sideThreshold
                width:sideBySide?lowerHost.firstGroupWidth:lowerView.width
                readonly property var fit:Packing.packing(5,width,lowerHost.plan(lowerView.width,lowerView.height).firstHeight,false,5)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:fit?fit.height:10
                Repeater{
                    model:[0,1,2,4]
                    ActionButton{
                        id:upperAction
                        required property int modelData
                        readonly property int actionIndex:modelData
                        objectName:"soulPane6LowerButton_"+(actionIndex+1)
                        width:lowerGrid.cell;height:width
                        x:(lowerGrid.width-(lowerGrid.columns*(width+2)-2))/2+(actionIndex%lowerGrid.columns)*(width+2)
                        y:5+Math.floor(actionIndex/lowerGrid.columns)*(height+2)
                        visible:width>=16&&Packing.complete(y,height,lowerView.contentY,lowerView.height)
                        label:actionIndex===0?"↳":actionIndex===1?"α":actionIndex===2?"":"";showLabel:actionIndex===0||actionIndex===1||actionIndex===2;selected:actionIndex===0?!!root.selectedLayer?.clipBaseId:actionIndex===1?!!root.selectedLayer?.protectAlpha:actionIndex===2?!!root.linkPlan.unlink&&root.viewport.doc.layerLinked(root.board,root.selectedLayer):actionIndex===4?!!(root.selectedLayer?.layerStyle?.colorOverlay?.enabled||root.selectedLayer?.layerStyle?.outline?.enabled||root.selectedLayer?.layerStyle?.dropShadow?.enabled||root.selectedLayer?.layerStyle?.outerGlow?.enabled):false;accentColor:Colors.white
                        available:actionIndex===0?root.clipAvailable:actionIndex===1?!!root.viewport?.doc.canProtectAlpha(root.selectedLayer):actionIndex===2?root.linkPlan.ok:actionIndex===4?root.paintLayerEditable:true
                        interactive:(actionIndex===0||actionIndex===1||actionIndex===2||actionIndex===4)&&available
                        hoverWhenUnavailable:actionIndex===0||actionIndex===1||actionIndex===2||actionIndex===4
                        Accessible.description:available?"":actionIndex===0?(root.targetLocked?"Layer or folder locked":root.selectedLayer?root.owner.layerClipUnavailableReason(root.board,root.selectedLayer):"Select an artwork layer"):actionIndex===1?"Select an unlocked color Raster layer":actionIndex===2?root.linkPlan.reason??"Select linked layers":actionIndex===4?"Select an unlocked artwork layer":""
                        Controls.ToolTip.visible:hovered&&!available&&Accessible.description!==""
                        Controls.ToolTip.delay:600;Controls.ToolTip.text:Accessible.description
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        Accessible.name:actionIndex===0?root.selectedLayer?.clipBaseId?"Remove clipping to lower layer":"Clip to layer below":actionIndex===1?"Protect Alpha":actionIndex===2?(root.linkPlan.unlink?"Unlink layers":"Link layers"):actionIndex===4?"Layer Style":"Unassigned Pane 6 button "+(actionIndex+1)
                        contentGlowSource:actionIndex===4?styleStar:labelItem
                        trackCustomGlowLocally:actionIndex===4
                        Canvas{
                            id:styleStar;objectName:"soulLayerStyleStar";anchors.centerIn:parent;width:parent.width*.66;height:width
                            visible:upperAction.actionIndex===4;renderTarget:Canvas.Image
                            onAvailableChanged:if(available)requestPaint()
                            onWidthChanged:requestPaint()
                            onPaint:{const c=getContext("2d");c.clearRect(0,0,width,height);PickerIcons.traceSolarStar(c,width/2,height/2,Math.min(width,height)*.45);c.fillStyle=Colors.white;c.fill();}
                        }
                        onLeftClicked:if(actionIndex===0)root.viewport.doc.toggleLayerClip();else if(actionIndex===1)root.viewport.doc.toggleProtectAlpha();else if(actionIndex===2)root.viewport.doc.toggleLayerLink();else if(actionIndex===4)styleDialog.edit(root.board,root.selectedLayer)
                    }
                }
                LockButton{
                    id:artworkLock;objectName:"soulPane6LowerButton_4"
                    width:lowerGrid.cell;height:width
                    x:(lowerGrid.width-(lowerGrid.columns*(width+2)-2))/2+(3%lowerGrid.columns)*(width+2)
                    y:5+Math.floor(3/lowerGrid.columns)*(height+2)
                    visible:width>=16&&Packing.complete(y,height,lowerView.contentY,lowerView.height)
                    locked:root.targetLocked
                    available:root.lockAvailable
                    hoverWhenUnavailable:true
                    Accessible.name:(locked?"Unlock":"Lock")+" selected layer or folder"
                    Accessible.description:available?"":"No selectable target or inherited lock"
                    Controls.ToolTip.visible:hovered&&!available&&Accessible.description!==""
                    Controls.ToolTip.delay:600
                    Controls.ToolTip.text:Accessible.description
                    onLockRequested:requestedLocked=>{
                        if(root.selectedFolder)root.viewport.doc.setFolderLocked(root.selectedFolder.id,requestedLocked)
                        else if(root.selectedLayer)root.viewport.doc.setLayerLocked(root.selectedLayer.id,requestedLocked)
                    }
                }

            }
            Item{
                id:lowerChoices
                objectName:"soulPane6ChoiceGroup"
                x:lowerGrid.sideBySide?lowerGrid.width+lowerHost.choiceGap:0;y:lowerGrid.sideBySide?4:lowerGrid.height
                width:lowerGrid.sideBySide?lowerView.width-x:lowerView.width
                height:24+(overflow?choiceScroll.reservedExtent:0)
                readonly property bool overflow:width<lowerHost.choiceMinimum
                readonly property real rowWidth:Math.max(width,lowerHost.choiceMinimum)
                // Keep all three contextual selectors one coherent row.
                // If the side is too small, the entire group moves below.
                // Extremely narrow rails use a bounded horizontal viewport.
                readonly property bool entirelyVisible:Packing.complete(y,height,lowerView.contentY,lowerView.height)
                Flickable{
                    id:choiceView
                    objectName:"soulPane6ChoiceHorizontalViewport"
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:24
                    contentWidth:lowerChoices.rowWidth;contentHeight:height;visible:lowerChoices.entirelyVisible
                    clip:true;flickableDirection:Flickable.HorizontalFlick;boundsBehavior:Flickable.StopAtBounds;interactive:lowerChoices.overflow
                    function reveal(x,w){
                        if(x<contentX)contentX=x;
                        else if(x+w>contentX+width)contentX=Math.min(contentWidth-width,x+w-width);
                    }
                    onContentWidthChanged:contentX=Math.max(0,Math.min(contentX,contentWidth-width))
                    onWidthChanged:contentX=Math.max(0,Math.min(contentX,contentWidth-width))
                    WheelHandler{
                        target:null;enabled:lowerChoices.overflow;blocking:true;acceptedModifiers:Qt.ShiftModifier
                        onWheel:event=>{const delta=event.angleDelta.x||event.angleDelta.y||event.pixelDelta.x||event.pixelDelta.y;if(delta)choiceView.contentX=Math.max(0,Math.min(choiceView.contentWidth-choiceView.width,choiceView.contentX+(delta<0?1:-1)*lowerHost.choiceCellMinimum));event.accepted=true;}
                    }
                    Row{
                        objectName:"soulPane6ChoiceSingleRow"
                        width:choiceView.contentWidth;height:24;spacing:lowerHost.choiceGap
                        Repeater{
                            model:3
                            Choice{
                                required property int index
                                choiceIndex:index+2;width:(lowerChoices.rowWidth-2*lowerHost.choiceGap)/3;height:24
                                onActiveFocusChanged:if(activeFocus)choiceView.reveal(x,width)
                            }
                        }
                    }
                }
                NeonScrollBar{
                    id:choiceScroll;objectName:"soulPane6ChoiceHorizontalScrollbar"
                    flickable:lowerChoices.overflow&&lowerChoices.entirelyVisible?choiceView:null;geometryHost:lowerChoices
                    orientation:Qt.Horizontal;boxLeftInset:0;boxRightEndInset:0;edgeInset:0
                    barAreaWidth:5;barHandleWidth:3;railWidth:1;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
                }
            }
            Item{
                id:upperActions
                objectName:"soulPane6UpperLayerActions"
                y:Math.max(lowerGrid.height,lowerChoices.y+lowerChoices.height)+4
                width:lowerView.width
                readonly property var plan:lowerHost.actionPlan(width)
                readonly property var fit:plan.actions
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:plan.natural
                Repeater{
                    model:[3,4,6,8]
                    LayerAction{
                        required property int index
                        required property int modelData
                        slotIndex:modelData
                        width:upperActions.cell;height:width
                        x:upperActions.width-3-(Math.min(upperActions.columns,4-Math.floor(index/upperActions.columns)*upperActions.columns)*(width+2)-2)+(index%upperActions.columns)*(width+2)
                        y:upperActions.plan.actionY+5+Math.floor(index/upperActions.columns)*(height+2)
                        visible:width>=16&&Packing.complete(upperActions.y+y,height,lowerView.contentY,lowerView.height)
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
    // Opaque control bands; the list alone lets the underlying chassis show.
    Rectangle{anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:lowerHost.bottom;color:Colors.dark;z:-1}
    Item{
        id:footer
        objectName:"soulPane6ActionFooter"
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        readonly property real naturalHeight:(Packing.packing(8,width,0,true,8)?.height??10)
        height:naturalHeight
        visible:height>=16;clip:true
        Rectangle{anchors.fill:parent;color:Colors.dark;z:-1}
        Flickable{
            id:footerView;objectName:"soulPane6FooterViewport"
            anchors.fill:parent;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            contentWidth:width;contentHeight:Math.max(height,secondRow.height)
            interactive:contentHeight>height
            Item{
                id:secondRow
                objectName:"soulPane6SecondRow"
                y:0;width:footerView.width
                readonly property var fit:Packing.packing(8,width,0,true,8)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:fit?fit.height:10
                Repeater{
                    model:[8,1]
                    ActionButton{
                        required property int index
                        required property int modelData
                        objectName:modelData===8?"soulNew8BitLayer":"soulNew1BitLayer"
                        readonly property int position:index+2
                        x:3+(position%secondRow.columns)*(width+2)
                        y:5+Math.floor(position/secondRow.columns)*(height+2)
                        width:secondRow.cell;height:width
                        visible:width>=16&&Packing.complete(y,height,footerView.contentY,footerView.height)
                        label:String(modelData);showLabel:true;accentColor:Colors.white
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        available:root.addAvailable;interactive:available
                        Accessible.name:"New "+modelData+"-bit Layer"
                        Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:600
                        Controls.ToolTip.text:Accessible.name
                        onLeftClicked:root.viewport.doc.addCoverageLayer(modelData)
                    }
                }
                ActionButton{
                    objectName:"soulNewHalftoneLayer"
                    readonly property int position:4
                    x:3+(position%secondRow.columns)*(width+2);y:5+Math.floor(position/secondRow.columns)*(height+2)
                    width:secondRow.cell;height:width
                    visible:width>=16&&Packing.complete(y,height,footerView.contentY,footerView.height)
                    label:"⠿";showLabel:true;accentColor:Colors.white;available:root.addAvailable;interactive:available
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Create Halftone layer";Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:600;Controls.ToolTip.text:Accessible.name
                    onLeftClicked:if(root.owner.addHalftoneLayer())halftoneDialog.edit(root.owner.selectedBoard,root.owner.selectedLayer(root.owner.selectedBoard))
                }
                Repeater{
                    model:[0,1,2,5]
                    LayerAction{
                        required property int index
                        required property int modelData
                        slotIndex:modelData
                        Component.onCompleted:if(slotIndex===0)root.addDropTarget=this
                        Component.onDestruction:if(root.addDropTarget===this)root.addDropTarget=null
                        width:secondRow.cell;height:width
                        readonly property int position:slotIndex===5?6:slotIndex===2?5:slotIndex
                        x:3+(position%secondRow.columns)*(width+2)
                        y:5+Math.floor(position/secondRow.columns)*(height+2)
                        visible:width>=16&&Packing.complete(y,height,footerView.contentY,footerView.height)
                    }
                }
                BurnButton{
                    id:layerBurn
                    objectName:"soulPane6SecondRight_8"
                    burnTargetKey:root.layerBurnKey
                    readonly property int position:7
                    width:secondRow.cell;height:width
                    x:secondRow.width-width-3;y:5+Math.floor(position/secondRow.columns)*(height+2)
                    visible:width>=16&&Packing.complete(y,height,footerView.contentY,footerView.height)
                    useStandardActionFace:true
                    available:root.deleteAvailable;interactive:available;hoverWhenUnavailable:true
                    keyboardActivationSignal:"leftClicked"
                    Accessible.name:root.selectedFolder?"Delete selected folder and contents":"Delete selected layer"
                    Accessible.description:burnNotice||(available?"Left twice or right once to burn exact selected layer or folder":!root.board?"No active canvas":root.actionBusy?"Finish active artwork edit":root.selectedFolder?root.folderDelete.reason:root.targetLocked?"Layer or folder locked":"Select an artwork layer")
                    Controls.ToolTip.visible:hovered;Controls.ToolTip.delay:600
                    Controls.ToolTip.text:burnNotice||(available?Accessible.name:Accessible.description)
                    onBurnArmed:key=>root.armLayerBurn(key)
                    onBurnCommitRequested:(key,token)=>root.commitLayerBurn(layerBurn,key,token)
                }
            }
        }
    }
    // The same canonical action and availability contract is mounted in either band.
    component LayerAction:ActionButton{
        required property int slotIndex
        objectName:slotIndex===8?"soulLayerReferenceAction":"soulPane6SecondRight_"+(slotIndex+1)
        id:layerAction
        label:slotIndex===0?"+":slotIndex===1?"◇":slotIndex===2?"▰":slotIndex===5?"◩":slotIndex===8?"⚑":"";showLabel:slotIndex===0||slotIndex===1||slotIndex===2||slotIndex===5||slotIndex===8;accentColor:Colors.white
        selected:slotIndex===0?root.dropLayer?.add===true:slotIndex===8?root.referencePlan.on===true:slotIndex===5&&root.viewport?.doc.maskEditing
        available:slotIndex===0?root.addAvailable:slotIndex===1?root.addAvailable&&!root.printLayer:slotIndex===2?root.folderAvailable:slotIndex===3?!root.actionBusy&&!root.printLayer&&root.transferPlan.ok:slotIndex===4?!root.actionBusy&&!root.printLayer&&root.combinePlan.ok:slotIndex===5?root.maskAvailable:slotIndex===6?root.duplicateAvailable:slotIndex===8?!root.actionBusy&&!root.printLayer&&root.referencePlan.ok:true
        interactive:available
        hoverWhenUnavailable:true
        Accessible.description:available?"":slotIndex===8?root.referencePlan.reason??"Select unlocked artwork":slotIndex===3?root.transferPlan.reason??"Finish active artwork edit":slotIndex===4?root.combinePlan.reason??"Finish active artwork edit":slotIndex===6?root.duplicatePlan.reason??"Finish active artwork edit":!root.board?"No active canvas":root.actionBusy?"Finish active artwork edit":slotIndex===0||slotIndex===1||slotIndex===2?"Destination folder locked or layer limit":root.targetLocked?"Layer or folder locked":"Select an artwork layer"
        Controls.ToolTip.visible:hovered&&(slotIndex===6||slotIndex===8||!available&&Accessible.description!=="")
        Controls.ToolTip.delay:600;Controls.ToolTip.text:available?Accessible.name:Accessible.description
        contentGlowEnabled:slotIndex!==3&&slotIndex!==4&&slotIndex!==6
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:slotIndex===0?"Create layer":slotIndex===1?"Create vector layer":slotIndex===2?"Create folder":slotIndex===3?"Transfer to lower layer":slotIndex===4?"Combine to layer below":slotIndex===5?(root.viewport?.doc.maskEditing?"Return to artwork":(root.selectedFolder??root.selectedLayer)?.mask?"Edit layer mask":"Create layer mask"):slotIndex===6?"Duplicate selected layer":slotIndex===8?(root.referencePlan.on?"Remove reference role":"Set reference layer"):"Unassigned Pane 6 second-row right button "+(slotIndex+1)
        SoulLayerActionIcon{
            objectName:slotIndex===3?"soulLayerTransferIcon":slotIndex===4?"soulLayerCombineIcon":slotIndex===6?"soulDuplicateLayerIcon":""
            visible:slotIndex===3||slotIndex===4||slotIndex===6;anchors.centerIn:parent
            width:Math.max(0,Math.min(layerAction.artworkFaceWidth-2,18));height:width
            kind:slotIndex===3?"transfer":slotIndex===4?"combine":"duplicate";ink:layerAction.foregroundColor
        }
        onLeftClicked:{if(slotIndex===0)root.viewport?.doc.addLayer();else if(slotIndex===1)root.viewport?.doc.addVectorLayer();else if(slotIndex===2)root.viewport?.doc.createFolder();else if(slotIndex===3)root.viewport?.mergeLayers("transfer");else if(slotIndex===4)root.viewport?.mergeLayers("below");else if(slotIndex===5)root.viewport?.doc.toggleLayerMask();else if(slotIndex===6)root.owner.duplicateRow();else if(slotIndex===8)root.owner.toggleReferenceLayer();}
    }
    SoulPaperProperties{id:paperProperties;parent:root;owner:root.owner;x:Math.max(0,root.width-width);y:34}
    SoulLayerDeleteDialog{
        id:deleteDialog;parent:root;owner:root.owner;x:Math.max(0,root.width-width);y:34
        onCommitted:root.viewport.forceActiveFocus()
    }

    Item{
        id:listHost
        objectName:"soulPane6ListHost"
        anchors.top:lowerHost.bottom;anchors.topMargin:1;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top;anchors.bottomMargin:1
        visible:height>=12;clip:true
        readonly property string mode:root.draft.pane6ListScrollbarMode
        readonly property bool overflow:list.contentHeight>list.height+.1
        readonly property bool reserve:mode!=="overflow"||overflow
        SoulWorkspaceRecess{objectName:"soulPane6ListBackground";anchors.fill:parent;z:-1}
        Rectangle{objectName:"soulPane6ListTopDivider";anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;height:1;color:Colors.rose;z:9}
        Rectangle{objectName:"soulPane6ListBottomDivider";anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;height:1;color:Colors.rose;z:9}
        ListView{
            id:list
            objectName:"soulPane6List"
            anchors.fill:parent;anchors.topMargin:1;anchors.bottomMargin:1;anchors.rightMargin:listHost.reserve?listBar.reservedExtent:0
            clip:true;spacing:2;boundsBehavior:Flickable.StopAtBounds
            // Inline spacers are part of contentExtent, not viewport margins:
            // they scroll away and the existing scrollbar sees exact range.
            header:Item{objectName:"soulPane6ListTopPadding";width:list.width;height:list.count?list.spacing:0}
            footer:Item{
                objectName:"soulPane6ListFooter";width:list.width;height:paperRow.height+(list.count?list.spacing:0)
                Item{id:paperRow;objectName:"soulPaperRow";width:parent.width;height:root.board&&!root.printLayer?30:0;visible:height>0
                    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.rose}
                    readonly property bool shown:!!root.board?.metadata?.paperColor
                    readonly property string swatch:root.board?.metadata?.paperColor??root.board?.metadata?.paperColorMemory??"#ffffff"
                    ModeButton{objectName:"soulPaperVisibility";width:18;height:parent.height;textOnly:true;bordered:false;labelText:paperRow.shown?"◉":"○";selected:paperRow.shown;interactive:root.owner.paperEditable(root.board);Accessible.name:paperRow.shown?"Hide paper backing":"Show paper backing";onTriggered:root.owner.togglePaper()}
                    Rectangle{x:20;anchors.verticalCenter:parent.verticalCenter;width:18;height:18;color:paperRow.swatch;opacity:paperRow.shown?1:.4;border.width:1;border.color:Colors.white}
                    ModeButton{objectName:"soulPaperName";x:40;width:Math.max(0,parent.width-x-24);height:parent.height;textOnly:true;bordered:false;labelText:paperRow.shown?"Paper":"Paper · Hidden";labelFontSize:9;doubleClickEnabled:true;interactive:root.owner.paperEditable(root.board);Accessible.name:"Edit paper color (nonpaintable backing)";onTriggered:paperProperties.edit(root.board);onDoubleTriggered:paperProperties.edit(root.board)}
                    ModeButton{objectName:"soulPaperGear";anchors.right:parent.right;width:22;height:parent.height;textOnly:true;bordered:true;borderThickness:1;settingsArtwork:true;labelText:"";interactive:root.owner.paperEditable(root.board);Accessible.name:"Paper properties";onTriggered:paperProperties.edit(root.board)}
                }
                Item{objectName:"soulPane6ListBottomPadding";anchors.top:paperRow.bottom;width:list.width;height:list.count?list.spacing:0}
            }
            interactive:listHost.overflow
            Keys.priority:Keys.BeforeItem
            Keys.onPressed:event=>{
                if(event.modifiers!==Qt.NoModifier||!list.activeFocus||root.editingLayer!==""||Shortcut.protectedEditorFocus(root.Window.window?.activeFocusItem))return;
                if(event.key===Qt.Key_Space){event.accepted=true;if(!event.isAutoRepeat)root.listPanHeld=true;return;}
                if(event.key!==Qt.Key_Delete)return;
                event.accepted=true;
                if(!event.isAutoRepeat)root.viewport.clearLayerPixels();
            }
            Keys.onReleased:event=>{if(event.key===Qt.Key_Space&&root.listPanHeld){root.listPanHeld=false;event.accepted=true;}}
            onActiveFocusChanged:if(!activeFocus)root.listPanHeld=false
            model:root.displayRows
            currentIndex:root.displayRows.findIndex(r=>r.id===(root.selectedFolder?.id??root.selectedLayer?.id))
            onCurrentIndexChanged:if(currentIndex>=0)positionViewAtIndex(currentIndex,ListView.Contain)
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
                        readonly property real indent:Math.min(width*.16,(folder.depth??0)*5)
                        readonly property real small:Math.min(16,Math.max(8,(width-indent)*.22))
                        readonly property bool chosen:root.selectedFolder?.id===folder.id
                        readonly property bool included:root.owner.rowSelectionIds.includes(folder.id)
                        readonly property color rowOutline:chosen?Colors.magenta:included?Colors.cyan:Colors.rose
                        readonly property real gearWidth:Math.max(10,Math.min(20,Math.floor((width-indent-small*2-16)*.34)))
                        readonly property bool effectiveLocked:root.viewport.doc.folderLocked(root.board,folder.id)
                        Rectangle{anchors.fill:parent;color:Colors.dark;z:-1}
                        Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:folderEntry.rowOutline;opacity:.75;z:3}
                        ModeButton{
                            objectName:"soulFolderVisibility_"+folderEntry.folder.id;x:folderEntry.indent;width:folderEntry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                            labelText:root.board?.soloVisibility?.target===folderEntry.folder.id?"★":folderEntry.folder.visible!==false?"◉":"○";selected:folderEntry.folder.visible!==false
                            onTriggered:if(activationModifiers&Qt.AltModifier)root.owner.toggleSolo(folderEntry.folder.id);else root.viewport.doc.setFolderVisible(folderEntry.folder.id,folderEntry.folder.visible===false)
                        }
                        ModeButton{
                            objectName:"soulFolderActive_"+folderEntry.folder.id;x:folderEntry.indent+folderEntry.small;width:folderEntry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:9
                            labelText:folderEntry.effectiveLocked?"":folderEntry.chosen?"✎﹏":"○";labelMaximumWidth:width-2
                            Accessible.name:"Select folder "+folderEntry.folder.name
                            onTriggered:root.selectListRow("folder",folderEntry.folder.id)
                        }
                        ModeButton{
                            objectName:"soulFolderExpand_"+folderEntry.folder.id;x:folderEntry.indent+folderEntry.small*2+1;width:14;height:parent.height;textOnly:true;bordered:false;labelText:folderEntry.folder.collapsed?"▸":"▾"
                            onTriggered:root.viewport.doc.toggleFolder(folderEntry.folder.id)
                        }
                        ModeButton{
                            id:folderNameplate;objectName:"soulFolderEntry_"+folderEntry.folder.id;property alias contextMenu:folderMenu
                            x:folderEntry.indent+folderEntry.small*2+16;width:Math.max(0,parent.width-x-folderEntry.gearWidth);height:parent.height;textOnly:true;bordered:false;customArtwork:true;labelText:"";selected:folderEntry.chosen||folderEntry.included;doubleClickEnabled:true
                            onTriggered:root.selectListRow("folder",folderEntry.folder.id)
                            DragHandler{target:null;enabled:!root.listPanHeld&&!root.kindFiltering&&!folderEntry.effectiveLocked&&root.editingLayer!==folderEntry.folder.id;acceptedButtons:Qt.LeftButton;acceptedModifiers:Qt.NoModifier;onActiveChanged:if(active){root.startLayerDrag(folderEntry.folder.id,false);root.updateLayerDrag(folderNameplate.mapToItem(list,centroid.position.x,centroid.position.y));}onActiveTranslationChanged:if(active)root.updateLayerDrag(folderNameplate.mapToItem(list,centroid.position.x,centroid.position.y));onGrabChanged:(transition,point)=>{if(transition===PointerDevice.CancelGrabExclusive)root.cancelLayerDrag();else if(transition===PointerDevice.UngrabExclusive)root.commitLayerDrag();}}
                            DragHandler{target:null;enabled:!root.listPanHeld&&!root.kindFiltering&&!folderEntry.effectiveLocked&&root.editingLayer!==folderEntry.folder.id;acceptedButtons:Qt.LeftButton;acceptedModifiers:Qt.AltModifier;onActiveChanged:if(active){root.startLayerDrag(folderEntry.folder.id,true);root.updateLayerDrag(folderNameplate.mapToItem(list,centroid.position.x,centroid.position.y));}onActiveTranslationChanged:if(active)root.updateLayerDrag(folderNameplate.mapToItem(list,centroid.position.x,centroid.position.y));onGrabChanged:(transition,point)=>{if(transition===PointerDevice.CancelGrabExclusive)root.cancelLayerDrag();else if(transition===PointerDevice.UngrabExclusive)root.commitLayerDrag();}}
                            onDoubleTriggered:if(!folderEntry.effectiveLocked)root.beginFolderRename(folderEntry.folder.id)
                            onWheel:e=>{const delta=e.angleDelta.y||e.pixelDelta.y;if(delta)root.viewport.doc.setFolderOpacity(folderEntry.folder.id,(folderEntry.folder.opacity??100)+(delta>0?1:-1));e.accepted=true;}
                            Column{anchors.fill:parent;anchors.margins:2;anchors.rightMargin:folderEntry.folder.mask?23:2
                                GohuText{width:parent.width;height:11;text:(root.kindContext(folderEntry.folder)?"CTX · ":"")+(folderEntry.folder.opacity??100)+"% Folder";font.pixelSize:8;color:folderNameplate.primaryColor;elide:Text.ElideRight}
                                GohuText{width:parent.width;height:11;text:root.editingLayer===folderEntry.folder.id?"":folderEntry.folder.name;font.pixelSize:9;color:folderNameplate.primaryColor;elide:Text.ElideRight}
                            }
                        }
                        SoulMaskThumbnail{
                            objectName:"soulFolderMaskMark_"+folderEntry.folder.id;z:8
                            visible:!!folderEntry.folder.mask&&width>=9
                            width:Math.min(20,Math.max(0,folderNameplate.width-8));height:width
                            x:folderNameplate.x+folderNameplate.width-width-1;y:(parent.height-height)/2
                            board:root.board;record:folderEntry.folder;owner:root.owner
                        }
                        ModeButton{
                            objectName:"soulFolderGear_"+folderEntry.folder.id;property var settingsMenu:propertiesDialog
                            x:parent.width-width;width:folderEntry.gearWidth;height:parent.height;z:7
                            visible:width>0&&root.editingLayer!==folderEntry.folder.id
                            textOnly:true;bordered:true;borderThickness:1;settingsArtwork:true;labelText:"";labelFontSize:Math.min(12,width-2)
                            selected:folderEntry.chosen
                            settingsInkActive:propertiesDialog.visible&&propertiesDialog.folderMode&&propertiesDialog.targetLayer===folderEntry.folder.id
                            idlePrimaryColor:Colors.yellow;selectedPrimaryColor:Colors.yellow
                            selectedFillColor:Qt.tint(Colors.black,Qt.alpha(folderEntry.rowOutline,.24))
                            perimeterGlowColor:selected?folderEntry.rowOutline:hoverPrimaryColor
                            border.color:folderEntry.rowOutline;Accessible.name:"Folder settings for "+folderEntry.folder.name
                            onTriggered:propertiesDialog.editFolder(root.board,folderEntry.folder)
                        }
                        MouseArea{
                            x:folderEntry.indent+folderEntry.small;width:Math.max(0,parent.width-x-folderEntry.gearWidth);height:parent.height;z:6
                            acceptedButtons:Qt.LeftButton;property string selectionMode:""
                            onPressed:mouse=>{const shift=!!(mouse.modifiers&Qt.ShiftModifier),ctrl=!!(mouse.modifiers&Qt.ControlModifier);selectionMode=shift?(ctrl?"range-add":"range"):ctrl?"toggle":"";mouse.accepted=selectionMode!=="";}
                            onClicked:root.selectListRow("folder",folderEntry.folder.id,selectionMode)
                        }
                        MouseArea{anchors.fill:parent;acceptedButtons:Qt.RightButton;z:5;onPressed:folderMenu.popup()}
                        Controls.Menu{id:folderMenu
                            Controls.MenuItem{objectName:"soulFolderDuplicate_"+folderEntry.folder.id;text:"Duplicate folder";enabled:root.owner.duplicateRowPlan(root.board,folderEntry.folder.id).ok;opacity:enabled?1:.34;onTriggered:root.owner.duplicateRow(folderEntry.folder.id)}
                            Controls.MenuItem{objectName:"soulFolderMoveLayer_"+folderEntry.folder.id;text:"Move active layer here";enabled:!!root.selectedLayer&&!root.targetLocked&&!folderEntry.effectiveLocked;onTriggered:root.viewport.doc.moveLayerToFolder(root.selectedLayer.id,folderEntry.folder.id)}
                            Controls.MenuItem{objectName:"soulFolderLockAction_"+folderEntry.folder.id;text:folderEntry.folder.locked?"Unlock folder":"Lock folder";enabled:root.owner.canToggleArtworkLock(root.board,null,folderEntry.folder);opacity:enabled?1:.34;onTriggered:root.viewport.doc.setFolderLocked(folderEntry.folder.id,!folderEntry.folder.locked)}
                        }
                        ApolloTextInput{id:folderRename;objectName:"soulFolderRename_"+folderEntry.folder.id;x:folderNameplate.x+2;y:13;width:Math.max(0,parent.width-x-folderEntry.gearWidth-2);height:13;visible:root.editingLayer===folderEntry.folder.id;color:folderNameplate.primaryColor;font.pixelSize:9;clip:true;selectByMouse:true;maximumLength:48
                            function commit(){const pane=root,id=folderEntry.folder.id,value=text;if(pane.viewport?.doc.renameFolder(id,value))pane.editingLayer="";}
                            function prepareRename(){if(visible){text=folderEntry.folder.name;folderRenameFocus.restart();}else folderRenameFocus.stop();}
                            onVisibleChanged:prepareRename()
                            Component.onCompleted:prepareRename()
                            Timer{id:folderRenameFocus;interval:1;onTriggered:if(folderRename.visible){folderRename.forceActiveFocus();folderRename.selectAll();}}
                            Keys.onReturnPressed:e=>{commit();e.accepted=true;}
                            Keys.onEnterPressed:e=>{commit();e.accepted=true;}
                            Keys.onEscapePressed:e=>{root.editingLayer="";e.accepted=true;}
                            onActiveFocusChanged:if(!activeFocus&&visible)root.editingLayer=""
                        }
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
                readonly property color rowOutline:chosen?Colors.magenta:layerEntry.mergeIncluded?Colors.cyan:Colors.rose
                readonly property bool compact:width<100
                readonly property real gearWidth:Math.max(10,Math.min(20,Math.floor((width-indent-small*2-1)*.34)))
                function beginLayerRename(){
                    if(effectiveLocked||root.actionBusy)return;
                    const pane=root,id=modelData.id;
                    if(!chosen&&!pane.viewport?.doc.selectLayer(id))return;
                    pane.editingLayer=id;
                }
                readonly property bool effectiveLocked:root.viewport.doc.layerLocked(root.board,modelData)
                readonly property var tag:root.viewport?.doc.layerTag(root.board,modelData)
                readonly property bool tagged:tag?.id!=="none"
                readonly property color tagColor:tagged?tag.hex:Colors.rose
                readonly property real tagLuma:tagColor.r*.299+tagColor.g*.587+tagColor.b*.114
                readonly property color tagInk:tagged&&tagLuma>.52?Colors.black:Colors.white
                readonly property color tagIdleInk:tagLuma<.16?Colors.white:tagLuma<.36?Qt.lighter(tagColor,2.5):tagColor
                Rectangle{anchors.fill:parent;color:Colors.dark;z:-1}
                Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:entry.rowOutline;opacity:.75;z:3}
                Rectangle{x:entry.indent;width:entry.small*2;height:parent.height;color:"transparent";border.width:entry.tagged?1:0;border.color:entry.tagColor;z:4}
                Rectangle{x:entry.indent+entry.small;width:1;height:parent.height;color:entry.tagged?entry.tagColor:entry.rowOutline;opacity:.75;z:3}
                Rectangle{x:entry.indent+entry.small*2;width:1;height:parent.height;color:entry.rowOutline;opacity:.75;z:3}
                ModeButton{
                    objectName:"soulLayerVisibility_"+entry.modelData.id
                    x:entry.indent;width:entry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:10;labelText:root.board?.soloVisibility?.target===entry.modelData.id?"★":entry.modelData.visible?"◉":"○"
                    selected:entry.modelData.visible
                    idlePrimaryColor:entry.tagged?entry.tagIdleInk:Colors.cyan
                    idleFillColor:entry.tagged?Qt.tint(Colors.black,Qt.alpha(entry.tagColor,.24)):Colors.black
                    labelMaximumWidth:width-2
                    enabled:!root.viewport?.doc.isAnimationCel(root.board,entry.modelData.id)
                    opacity:enabled?1:.5
                    Accessible.description:"Alt+click to solo or restore prior visibility";Accessible.name:enabled?(entry.modelData.visible?"Hide ":"Show ")+entry.modelData.name:"Cel visibility follows selected drawing"
                    onTriggered:if(activationModifiers&Qt.AltModifier)root.owner.toggleSolo(entry.modelData.id);else root.viewport?.doc.setLayerVisible(entry.modelData.id,!entry.modelData.visible)
                }
                ModeButton{
                    id:activeLayerButton
                    objectName:"soulLayerActive_"+entry.modelData.id
                    property alias contextMenu:layerLockMenu
                    x:entry.indent+entry.small;width:entry.small;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:entry.effectiveLocked?"":entry.chosen?(width>=22?"⌯✎﹏":"✎﹏"):"○";labelMaximumWidth:width-2
                    customArtwork:entry.chosen&&!entry.effectiveLocked;customPrimaryGlowSource:activeEditIconHost
                    // AppControlW controlModeIconRight: same mirrored RUN symbol, one trailing line removed.
                    // Sampling the untransformed host preserves the child mirror and optical scale.
                    Item{
                        id:activeEditIconHost
                        objectName:"soulLayerActiveEditGlowHost_"+entry.modelData.id
                        visible:activeLayerButton.customArtwork;anchors.fill:parent
                        GohuText{id:activeEditIcon;objectName:"soulLayerActiveEditGlyph_"+entry.modelData.id;anchors.centerIn:parent;text:activeLayerButton.labelText;color:activeLayerButton.primaryColor;font.pixelSize:11;scale:Math.min(1,Math.max(0,(activeLayerButton.width-1)/Math.max(1,implicitWidth)));transform:Scale{origin.x:activeEditIcon.width/2;origin.y:activeEditIcon.height/2;xScale:-1}}
                    }
                    idlePrimaryColor:entry.tagged?entry.tagIdleInk:Colors.cyan
                    idleFillColor:entry.tagged?Qt.tint(Colors.black,Qt.alpha(entry.tagColor,.24)):Colors.black
                    Accessible.name:(entry.effectiveLocked?"Locked layer ":entry.chosen?"Active layer ":"Select layer ")+entry.modelData.name
                    onTriggered:root.selectListRow("layer",entry.modelData.id)
                }
                ModeButton{
                    id:layerEntry
                    objectName:"soulLayerEntry_"+entry.modelData.id
                    x:entry.indent+entry.small*2+1;width:Math.max(0,parent.width-x-(entry.compact?0:entry.gearWidth));height:parent.height
                    textOnly:true;customArtwork:true;labelText:"";bordered:false
                    selected:entry.chosen||mergeIncluded
                    Accessible.name:entry.modelData.name+" "+entry.modelData.opacity+" percent"+(entry.modelData.draftLayer===true?", draft excluded from export":"")
                    Accessible.description:root.kindContext(entry.modelData)?"Selected context outside the current kind filter. Clear filters to reorder.":root.kindFiltering?"Clear filters to reorder the complete stack.":""
                    Controls.ToolTip.visible:hovered&&root.kindFiltering
                    Controls.ToolTip.delay:600;Controls.ToolTip.text:Accessible.description
                    doubleClickEnabled:true
                    onTriggered:root.selectListRow("layer",entry.modelData.id)
                    onWheel:e=>{const delta=e.angleDelta.y||e.pixelDelta.y;if(delta)root.viewport?.doc.setLayerOpacity(entry.modelData.id,entry.modelData.opacity+(delta>0?1:-1));e.accepted=true;}
                    DragHandler{id:layerDrag;target:null;enabled:!root.listPanHeld&&!root.kindFiltering&&!entry.effectiveLocked&&root.editingLayer!==entry.modelData.id;acceptedButtons:Qt.LeftButton;acceptedModifiers:Qt.NoModifier;onActiveChanged:if(active){root.startLayerDrag(entry.modelData.id);root.updateLayerDrag(layerEntry.mapToItem(list,centroid.position.x,centroid.position.y));}onActiveTranslationChanged:if(active)root.updateLayerDrag(layerEntry.mapToItem(list,centroid.position.x,centroid.position.y));onGrabChanged:(transition,point)=>{if(transition===PointerDevice.CancelGrabExclusive)root.cancelLayerDrag();else if(transition===PointerDevice.UngrabExclusive)root.commitLayerDrag();}}
                    DragHandler{id:layerDuplicateDrag;target:null;enabled:!root.listPanHeld&&!root.kindFiltering&&!entry.effectiveLocked&&root.editingLayer!==entry.modelData.id;acceptedButtons:Qt.LeftButton;acceptedModifiers:Qt.AltModifier;onActiveChanged:if(active){root.startLayerDrag(entry.modelData.id,true);root.updateLayerDrag(layerEntry.mapToItem(list,centroid.position.x,centroid.position.y));}onActiveTranslationChanged:if(active)root.updateLayerDrag(layerEntry.mapToItem(list,centroid.position.x,centroid.position.y));onGrabChanged:(transition,point)=>{if(transition===PointerDevice.CancelGrabExclusive)root.cancelLayerDrag();else if(transition===PointerDevice.UngrabExclusive)root.commitLayerDrag();}}
                    onDoubleTriggered:if(root.owner.isPerspectiveLayer(entry.modelData))root.viewport.beginPerspectiveEdit(entry.modelData.id);else entry.beginLayerRename()
                    readonly property bool mergeIncluded:root.viewport?.doc.mergeSelectionIds.includes(entry.modelData.id)??false

                    GohuText{objectName:"soulLayerClipMark_"+entry.modelData.id;anchors.right:parent.right;anchors.rightMargin:(entry.compact?entry.gearWidth:0)+(layerEntry.mergeIncluded?12:2);anchors.top:parent.top;anchors.topMargin:2;visible:!!entry.modelData.clipBaseId;text:root.viewport.doc.layerClipResolved(root.board,entry.modelData)?"↳":"!↳";color:root.viewport.doc.layerClipResolved(root.board,entry.modelData)?Colors.rose:Colors.yellow;font.pixelSize:9;z:3}
                    GohuText{objectName:"soulLayerMergeMark_"+entry.modelData.id;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:2;anchors.rightMargin:2+(entry.compact?entry.gearWidth:0);visible:layerEntry.mergeIncluded;text:"+";color:Colors.cyan;font.pixelSize:10;z:3}
                    readonly property bool compact:entry.compact
                    readonly property real thumbnailSize:Math.max(0,Math.min(compact?21:24,compact?width-8-entry.gearWidth:height-4))
                    readonly property int opacityLineHeight:11
                    readonly property int nameLineHeight:compact?12:13
                    readonly property int namePixelSize:compact?11:12
                    Rectangle{objectName:"soulLayerTagSwatch_"+entry.modelData.id;x:2;y:2;width:5;height:5;color:entry.tagged?entry.tagColor:"transparent";border.width:1;border.color:Colors.white;visible:entry.tagged}
                    SoulLayerThumbnail{objectName:"soulLayerThumb_"+entry.modelData.id;x:entry.tagged?8:2;y:2;width:layerEntry.thumbnailSize;height:width;board:root.board;layerRecord:entry.modelData;stars:root.viewport?.guideStars??[];prefix:"soulLayerThumb_"+entry.modelData.id}
                    Column{
                        x:layerEntry.compact?2:layerEntry.thumbnailSize+(entry.tagged?10:4);y:layerEntry.compact?layerEntry.thumbnailSize+2:2;width:Math.max(0,parent.width-x-2-(!layerEntry.compact&&entry.modelData.mask?22:0));height:Math.max(0,parent.height-y-2);spacing:0
                        GohuText{
                            objectName:"soulLayerOpacity_"+entry.modelData.id
                            width:parent.width;height:layerEntry.opacityLineHeight;text:(root.kindContext(entry.modelData)?"CTX · ":"")+(entry.modelData.positionLocked?"POS· ":"")+(entry.modelData.draftLayer===true?"D· ":"")+(entry.modelData.referenceLayer?"⚑ ":"")+(root.viewport.doc.layerLinked(root.board,entry.modelData)?" ":"")+entry.modelData.opacity+"% "+root.viewport.doc.layerType(entry.modelData);font.pixelSize:10;color:layerEntry.primaryColor;elide:Text.ElideRight
                        }
                        GohuText{objectName:"soulLayerName_"+entry.modelData.id;width:parent.width;height:layerEntry.nameLineHeight;text:root.editingLayer===entry.modelData.id?"":entry.modelData.name;font.pixelSize:layerEntry.namePixelSize;color:layerEntry.primaryColor;elide:Text.ElideRight}
                    }
                }
                SoulMaskThumbnail{
                    objectName:"soulLayerMaskMark_"+entry.modelData.id;z:8
                    width:Math.min(20,Math.max(0,layerEntry.width-layerEntry.thumbnailSize-4));height:width
                    visible:!!entry.modelData.mask&&width>=9
                    x:Math.max(layerEntry.x,layerEntry.x+layerEntry.width-width-2-(entry.compact?entry.gearWidth:0)-(entry.modelData.clipBaseId?12:0)-(layerEntry.mergeIncluded?10:0));y:2
                    board:root.board;record:entry.modelData;owner:root.owner
                }
                ModeButton{
                    id:layerGear
                    objectName:"soulLayerGear_"+entry.modelData.id
                    property var settingsMenu:propertiesDialog
                    x:parent.width-width;y:0;width:entry.gearWidth;height:entry.compact?Math.min(22,parent.height):parent.height
                    z:7;visible:width>0&&root.editingLayer!==entry.modelData.id
                    textOnly:true;bordered:true;borderThickness:1;settingsArtwork:true;labelText:"";labelFontSize:Math.min(12,width-2)
                    selected:entry.chosen||layerEntry.mergeIncluded
                    settingsInkActive:propertiesDialog.visible&&!propertiesDialog.folderMode&&propertiesDialog.targetLayer===entry.modelData.id
                    idlePrimaryColor:Colors.yellow;selectedPrimaryColor:Colors.yellow
                    selectedFillColor:Qt.tint(Colors.black,Qt.alpha(entry.rowOutline,.24))
                    perimeterGlowColor:selected?entry.rowOutline:hoverPrimaryColor
                    border.color:entry.rowOutline
                    Accessible.name:"Layer settings for "+entry.modelData.name
                    onTriggered:if(root.owner.isPerspectiveLayer(entry.modelData))root.viewport.beginPerspectiveEdit(entry.modelData.id);else propertiesDialog.edit(root.board,entry.modelData)
                }
                MouseArea{
                    x:activeLayerButton.x;width:parent.width-x-(entry.compact?0:entry.gearWidth);height:parent.height;z:6;acceptedButtons:Qt.LeftButton
                    property string selectionMode:""
                    onPressed:mouse=>{
                        const shift=!!(mouse.modifiers&Qt.ShiftModifier),ctrl=!!(mouse.modifiers&Qt.ControlModifier);
                        selectionMode=shift?(ctrl?"range-add":"range"):ctrl?"toggle":"";
                        mouse.accepted=selectionMode!=="";
                    }
                    onClicked:root.selectListRow("layer",entry.modelData.id,selectionMode)
                }
                MouseArea{anchors.fill:parent;z:5;acceptedButtons:Qt.RightButton;onPressed:layerLockMenu.popup()}
                Controls.Menu{
                id:layerLockMenu;objectName:"soulLayerLockMenu_"+entry.modelData.id
                popupType:Controls.Popup.Item
                width:Math.min(230,Math.max(160,root.Window.width-10));padding:2
                background:Rectangle{color:Colors.dark;border.color:Colors.magenta;border.width:1}
                LayerMenuAction{text:entry.modelData.name+" · "+root.owner.layerType(entry.modelData);enabled:false}
                LayerMenuAction{objectName:"soulLayerRenameAction_"+entry.modelData.id;text:"Rename layer";enabled:!entry.effectiveLocked&&!root.actionBusy;opacity:enabled?1:.34;onTriggered:entry.beginLayerRename()}
                LayerMenuAction{objectName:"soulLayerLockAction_"+entry.modelData.id;text:entry.modelData.locked?"Unlock layer":"Lock layer";enabled:root.owner.canToggleArtworkLock(root.board,entry.modelData,null);opacity:enabled?1:.34;onTriggered:root.viewport?.doc.setLayerLocked(entry.modelData.id,!entry.modelData.locked)}
                LayerMenuAction{objectName:"soulSoloLayer_"+entry.modelData.id;text:root.board?.soloVisibility?.target===entry.modelData.id?"Restore layer visibility":"Solo layer";enabled:root.owner.soloAvailable(root.board,entry.modelData.id);opacity:enabled?1:.34;onTriggered:root.owner.toggleSolo(entry.modelData.id)}
                LayerMenuAction{objectName:"soulPositionLock_"+entry.modelData.id;text:entry.modelData.positionLocked?"Unlock position":"Lock position";visible:root.owner.positionLockEligible(root.board,entry.modelData);enabled:root.owner.canSetPositionLock(root.board,entry.modelData);opacity:enabled?1:.34;onTriggered:root.owner.setLayerPositionLocked(entry.modelData.id,!entry.modelData.positionLocked)}
                LayerMenuAction{objectName:"soulHalftoneLayerSettings";settingsArtwork:true;text:"Halftone settings";visible:entry.modelData.storageType==="halftone";enabled:visible&&!entry.effectiveLocked&&!root.actionBusy;onTriggered:root.openHalftone(entry.modelData.id)}
                LayerMenuAction{objectName:"soulCoverageLayerTint";text:"Tint layer with current ink";visible:root.owner.coverageLayer(entry.modelData);enabled:visible&&!entry.effectiveLocked&&!root.actionBusy&&(root.draft?.colorDraft?.selectedAlpha??0)>0;onTriggered:root.owner.setCoverageTint(entry.modelData.id,root.draft.colorDraft.selectedHex)}
                LayerMenuAction{objectName:"soulLayerMaskEdit_"+entry.modelData.id;text:entry.modelData.mask?"Edit layer mask":"Create layer mask";enabled:!entry.effectiveLocked&&!root.actionBusy&&!root.printLayer&&!root.owner.isGuideLayer(entry.modelData);opacity:enabled?1:.34;onTriggered:root.editMaskForRow(entry.modelData.id)}
                LayerMenuAction{objectName:"soulLayerMaskInvert_"+entry.modelData.id;text:"Invert layer mask";enabled:root.owner.canInvertLayerMask(entry.modelData.id);opacity:enabled?1:.34;onTriggered:root.owner.invertLayerMask(entry.modelData.id)}
                LayerMenuAction{objectName:"soulLayerMaskSelection_"+entry.modelData.id;text:"Mask from selection";enabled:root.selectedLayer?.id===entry.modelData.id&&root.owner.canMaskFromSelection();opacity:enabled?1:.34;onTriggered:root.owner.maskFromSelection()}
                LayerMenuAction{objectName:"soulLayerMaskToggle_"+entry.modelData.id;text:entry.modelData.mask?.enabled?"Disable layer mask":"Enable layer mask";enabled:!!entry.modelData.mask&&!entry.effectiveLocked&&!root.actionBusy;opacity:enabled?1:.34;onTriggered:root.viewport.doc.setLayerMaskEnabled(entry.modelData.id,!entry.modelData.mask.enabled)}
                LayerMenuAction{text:"Move to root";enabled:!!entry.modelData.folderId&&!entry.effectiveLocked&&!root.actionBusy;opacity:enabled?1:.34;onTriggered:root.viewport.doc.moveLayerToFolder(entry.modelData.id,"")}
                LayerMenuAction{objectName:"soulLayerMergeToggle_"+entry.modelData.id;enabled:!root.printLayer;text:layerEntry.mergeIncluded?"Remove from merge selection":"Include in merge selection";onTriggered:root.viewport.doc.toggleLayerMerge(entry.modelData.id)}
                LayerMenuAction{text:"Clear merge selection ("+root.viewport.doc.mergeSelectionIds.length+")";enabled:root.viewport.doc.mergeSelectionIds.length>0;onTriggered:root.viewport.doc.clearLayerMerge()}
                LayerMenuAction{objectName:"soulCopyLayerStyle_"+entry.modelData.id;text:"Copy layer style";enabled:root.owner.canCopyLayerStyle(root.board,entry.modelData);opacity:enabled?1:.34;onTriggered:root.owner.copyLayerStyle(entry.modelData.id)}
                LayerMenuAction{objectName:"soulPasteLayerStyle_"+entry.modelData.id;text:"Paste layer style";enabled:!root.actionBusy&&root.owner.canPasteLayerStyle(root.board,entry.modelData);opacity:enabled?1:.34;onTriggered:root.owner.pasteLayerStyle(entry.modelData.id)}
                LayerMenuAction{objectName:"soulNewAdjustmentLayer";text:"New adjustment layer";enabled:root.addAvailable&&!root.printLayer;onTriggered:root.openAdjustment(entry.modelData.id,true)}
                LayerMenuAction{objectName:"soulEditAdjustmentLayer";text:"Edit adjustment";visible:root.owner.adjustmentLayer(entry.modelData);enabled:visible&&!entry.effectiveLocked&&!root.actionBusy;onTriggered:root.openAdjustment(entry.modelData.id,false)}
                LayerMenuAction{objectName:"soulNewVectorLayer";text:"New vector layer";enabled:root.addAvailable&&!root.printLayer;opacity:enabled?1:.34;onTriggered:root.viewport.doc.addVectorLayer()}
                LayerMenuAction{objectName:"soulNewRasterLayer";text:root.owner?.rgbaTileEnabled&&root.board?.metadata?.colorExpression==="RGB"?"New tiled raster layer":"New raster layer";enabled:root.addAvailable&&!root.printLayer;opacity:enabled?1:.34;onTriggered:root.viewport.doc.addRasterLayer()}
                LayerMenuAction{text:"Merge below";enabled:!root.actionBusy&&!root.printLayer&&root.owner.mergePlan("below",entry.modelData.id).ok;opacity:enabled?1:.34;onTriggered:root.mergeBelowForRow(entry.modelData.id)}
                LayerMenuAction{text:"Merge selected";enabled:!root.actionBusy&&!root.printLayer&&root.owner.mergePlan("selected").ok;opacity:enabled?1:.34;onTriggered:root.viewport.mergeLayers("selected")}
                LayerMenuAction{text:"Merge visible";enabled:!root.actionBusy&&!root.printLayer&&root.owner.mergePlan("visible").ok;opacity:enabled?1:.34;onTriggered:root.viewport.mergeLayers("visible")}}
                ApolloTextInput{
                    id:renameInput
                    objectName:"soulLayerRename_"+entry.modelData.id
                    x:layerEntry.x+(layerEntry.compact?2:layerEntry.thumbnailSize+(entry.tagged?10:4));y:(layerEntry.compact?layerEntry.thumbnailSize+2:2)+layerEntry.opacityLineHeight;width:Math.max(0,layerEntry.x+layerEntry.width-x-2);height:layerEntry.nameLineHeight
                    visible:root.editingLayer===entry.modelData.id
                    color:layerEntry.primaryColor;font.pixelSize:layerEntry.namePixelSize;clip:true;selectByMouse:true;maximumLength:48
                    function commit(){const pane=root,id=entry.modelData.id,value=text;if(pane.viewport?.doc.renameLayer(id,value)){pane.editingLayer="";return true;}return false;}
                    function cancel(){root.editingLayer="";}
                    function prepareRename(){if(visible){text=entry.modelData.name;renameFocus.restart();}else renameFocus.stop();}
                    onVisibleChanged:prepareRename()
                    Component.onCompleted:prepareRename()
                    Timer{id:renameFocus;interval:1;onTriggered:if(renameInput.visible){renameInput.forceActiveFocus();renameInput.selectAll();}}
                    Keys.onReturnPressed:e=>{commit();e.accepted=true;}
                    Keys.onEnterPressed:e=>{commit();e.accepted=true;}
                    Keys.onEscapePressed:e=>{cancel();e.accepted=true;}
                    onActiveFocusChanged:if(!activeFocus&&visible)cancel()
                }
                }
                }
            }
        }
        MouseArea{
            objectName:"soulPane6SpacePan"
            anchors.fill:list;z:10
            visible:root.listPanHeld&&listHost.overflow&&!root.dragLayer
            enabled:visible;acceptedButtons:Qt.LeftButton;preventStealing:true
            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
            property real startY:0
            property real startScroll:0
            onPressed:m=>{list.cancelFlick();startY=m.y;startScroll=list.contentY;}
            onPositionChanged:m=>{if(pressed)list.contentY=Math.max(list.originY,Math.min(list.originY+Math.max(0,list.contentHeight-list.height),startScroll+startY-m.y));}
        }
        Rectangle{objectName:"soulLayerDropPreview";z:8;visible:!!root.dropLayer&&!root.dropLayer.add;x:0;y:list.y+(root.dropLayer?.y??0);width:list.width;height:root.dropLayer?.height??0;color:Colors.black;opacity:.15;border.width:1;border.color:Colors.rose}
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
    }
    NeonScrollBar{
        id:bodyBar;objectName:"soulPane6BodyScrollbar";flickable:root.bodyOverflow&&root.width>=55?bodyScroll:null;geometryHost:root
        handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
    readonly property var backdropHole:{
        const top=Math.max(0,listHost.y-bodyScroll.contentY),bottom=Math.min(height,listHost.y+listHost.height-bodyScroll.contentY);
        return listHost.visible&&bottom>top?({x:listHost.x,y:top,width:listHost.width,height:bottom-top,ellipse:false}):null;
    }
}
