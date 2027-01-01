import QtQuick
import QtQuick.Controls as QQC
import "CreationStationPickerIcons.js" as PickerIcons
import "../components"

Item {
    id: pane
    objectName: "creationStationPalettePane"
    required property var draft
    property bool screenPicking:false
    property string screenNotice:"SAMPLE DESKTOP COLOR"
    property string screenTarget:""
    property var pendingScreenResult:null
    onScreenPickingChanged:if(screenPicking)screenNoticeReset.stop();else screenNoticeReset.restart()
    Timer {id:screenNoticeReset;interval:5000;repeat:false;onTriggered:pane.screenNotice="SAMPLE DESKTOP COLOR"}
    Timer {
        id:screenSettle;interval:0;repeat:false
        onTriggered:{
            const result=pane.pendingScreenResult;pane.pendingScreenResult=null;
            if(result)pane.settleScreenPick(result.code,result.payload);
        }
    }
    function queueScreenResult(code,payload){
        if(!screenPicking)return;
        pendingScreenResult={code:code,payload:payload};screenSettle.restart();
    }
    function startScreenPick(){
        if(screenPicking||draft.gestureBefore!==null||!draft.selectedRole)return false;
        screenSettle.stop();pendingScreenResult=null;
        screenTarget=JSON.stringify([draft.selectedCatalogKey,draft.document.revision,draft.editSnapshot()]);
        screenNotice="CLICK ONE PIXEL // ESC CANCEL";
        screenPicking=true;return true;
    }
    function settleScreenPick(code,payload){
        if(!screenPicking)return false;
        screenSettle.stop();pendingScreenResult=null;
        screenPicking=false;
        const original=screenTarget;screenTarget="";
        if(code!==0){screenNotice=code===1?"SAMPLE CANCELLED":code===70?"PICK TIMEOUT":code===65?"INVALID SAMPLE":"SCREEN PICKER UNAVAILABLE";return false;}
        if(draft.gestureBefore!==null||original!==JSON.stringify([draft.selectedCatalogKey,draft.document.revision,draft.editSnapshot()])){
            screenNotice="DRAFT CHANGED // SAMPLE REFUSED";return false;
        }
        if(!draft.applyScreenSample(payload)){screenNotice="INVALID SAMPLE";return false;}
        screenNotice="SAMPLED "+payload;return true;
    }
    Loader {
        id:screenReader;active:pane.screenPicking;source:"CreationStationScreenColorReader.qml"
        onStatusChanged:if(status===Loader.Error&&pane.screenPicking)pane.queueScreenResult(69,"")
    }
    Connections {
        target:screenReader.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){pane.queueScreenResult(code,payload)}
    }
    readonly property var shapes: [
        {id:"square",label:"Square"},{id:"circle",label:"Circle"},{id:"triangle",label:"Triangle"},{id:"star",label:"Star"}
    ]
    readonly property var channels: ["Hue","Saturation","Brightness"]
    function channelValue(index) {
        return index===0?Math.min(359,Math.round(draft.hue*360))
             : index===1?Math.round(draft.saturation*100):Math.round(draft.brightness*100);
    }
    function channelInk(index, t) {
        return index===0 ? Qt.hsva(t%1,1,1,1)
             : index===1 ? Qt.hsva(draft.hue,t,draft.brightness,1)
             : Qt.hsva(draft.hue,draft.saturation,t,1);
    }
    function setChannel(index, value) {
        return draft.editHsv(index===0?value/360:draft.hue,
                             index===1?value/100:draft.saturation,
                             index===2?value/100:draft.brightness);
    }
    // Keep the palette itself on the same lower edge as other navigation.
    // +/- stay available when the swatch row needs horizontal scrolling.
    Item {
        id: paletteRail
        objectName:"creationStationSwatchRail"
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:Math.min(30,pane.height)
        ModeButton {
            id: removeButton
            objectName:"creationStationRemoveSwatch"
            anchors.left:parent.left
            width:28;height:parent.height;textOnly:true;bordered:false
            labelText:"−";labelFontSize:15
            enabled:draft.canRemoveSelected
            opacity:enabled?1:.35
            Accessible.name:enabled?"Remove selected draft color":draft.selectedIsExtra?"Keep at least one color":"Required core role cannot be removed"
            activeFocusOnTab:visible&&enabled
            keyboardActive:activeFocus;keyboardSelected:activeFocus
            Keys.onReturnPressed:draft.removeSelectedSwatch()
            Keys.onSpacePressed:draft.removeSelectedSwatch()
            onTriggered:draft.removeSelectedSwatch()
        }
        ModeButton {
            id: addButton
            objectName:"creationStationAddSwatch"
            anchors.right:parent.right
            width:28;height:parent.height;textOnly:true;bordered:false
            labelText:"+";labelFontSize:15
            enabled:draft.customSwatches.length<draft.maxExtraSwatches&&draft.gestureBefore===null
            opacity:enabled?1:.35
            Accessible.name:"Duplicate selected color as a new draft swatch"
            activeFocusOnTab:visible&&enabled
            keyboardActive:activeFocus;keyboardSelected:activeFocus
            function addColor() { draft.addSwatch(); swatchReveal.restart(); }
            Keys.onReturnPressed:addColor()
            Keys.onSpacePressed:addColor()
            onTriggered:addColor()
        }
        Flickable {
            id: swatchScroll
            objectName:"creationStationSwatchScroll"
            anchors.left:removeButton.right;anchors.leftMargin:5
            anchors.right:addButton.left;anchors.rightMargin:5
            height:parent.height
            contentWidth:Math.max(width,draft.swatchNames.length*46 + swatches.spacing*(draft.swatchNames.length-1))
            contentHeight:height
            boundsBehavior:Flickable.StopAtBounds
            flickableDirection:Flickable.HorizontalFlick
            interactive:contentWidth>width
            clip:interactive
            function revealSelection() {
                const index=draft.swatchNames.indexOf(draft.selectedRole);
                const count=draft.swatchNames.length;
                if(index<0||count===0) return;
                const itemWidth=(contentWidth-swatches.spacing*(count-1))/count;
                const itemX=index*(itemWidth+swatches.spacing);
                if(itemX<contentX) contentX=itemX;
                else if(itemX+itemWidth>contentX+width)
                    contentX=itemX+itemWidth-width;
            }
            // Owned one-shot: destroying the pane cancels pending work.
            Timer { id:swatchReveal; interval:0; repeat:false; onTriggered:swatchScroll.revealSelection() }
            Component.onCompleted:swatchReveal.restart()
            onWidthChanged:if(swatchReveal)swatchReveal.restart()
            // A wheel-only surface over the swatch buttons preserves
            // actual click and Flickable drag ownership below. It forwards
            // both mouse detents and touchpad pixels to the shared rail.
            MouseArea {
                x:swatchScroll.contentX;y:0
                width:swatchScroll.width;height:swatchScroll.height
                z:10
                acceptedButtons:Qt.NoButton
                scrollGestureEnabled:true
                enabled:swatchScroll.interactive
                onWheel:wheel=>swatchRail.handleWheel(wheel)
            }
            Row {
                id: swatches
                objectName:"creationStationPaletteSwatches"
                width:swatchScroll.contentWidth;height:swatchScroll.height;spacing:4
                Repeater {
                    id: swatchRepeater
                    model:draft.swatchNames
                    Item {
                        required property string modelData
                        width:(swatches.width-swatches.spacing*(draft.swatchNames.length-1))/draft.swatchNames.length
                        height:swatches.height
                        CreationStationSwatchButton {
                            swatchInk:draft.colorFor(modelData)
                            paletteSelection:true
                            objectName:"creationStationSwatch_"+modelData
                            width:parent.width;height:Math.min(19,parent.height)
                            label:"";showLabel:false
                            accentColor:Colors.white
                            idleFillColor:swatchArt.faceFill
                            selected:draft.selectedRole===modelData
                            acceptedButtons:Qt.LeftButton
                            keyboardActivationSignal:"leftClicked"
                            Accessible.name:draft.labelFor(modelData)+" "+draft.colorFor(modelData)
                            activeFocusOnTab:visible&&enabled
                            keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus) {
                                if(parent.x<swatchScroll.contentX) swatchScroll.contentX=parent.x;
                                else if(parent.x+parent.width>swatchScroll.contentX+swatchScroll.width)
                                    swatchScroll.contentX=parent.x+parent.width-swatchScroll.width;
                            }
                            Keys.onReturnPressed:draft.selectRole(modelData)
                            Keys.onSpacePressed:draft.selectRole(modelData)
                            onLeftClicked:{forceActiveFocus();draft.selectRole(modelData)}
                            onWheel:wheel=>swatchRail.handleWheel(wheel)
                            contentGlowEnabled:false
                            CreationStationColorSwatch {
                                id:swatchArt
                                objectName:"creationStationSwatchArt_"+modelData
                                anchors.fill:parent;anchors.margins:1
                                ink:draft.colorFor(modelData)
                            }
                        }
                        GohuText {
                            anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                            horizontalAlignment:Text.AlignHCenter
                            text:draft.labelFor(modelData)
                            color:draft.selectedRole===modelData?Colors.magenta:Colors.white
                            font.pixelSize:8;elide:Text.ElideRight
                        }
                    }
                }
            }
        }
        // The existing eight-pixel separation above swatches owns this
        // narrow horizontal rail; no swatch or +/- footprint is removed.
        NeonScrollBar {
            id:swatchRail
            objectName:"creationStationSwatchScrollbar"
            flickable:swatchScroll
            orientation:Qt.Horizontal
            horizontalWheelMode:"convert"
            geometryMode:"viewport"
            placement:"top"
            topEdgeInset:-7
            handleStyle:"bar"
            barAreaWidth:6;barHandleWidth:5;railWidth:2
            railColor:Colors.cyan;handleColor:Colors.magenta
            visible:scrollable
        }
    }
    Flickable {
        id: scroll
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        anchors.bottom:paletteRail.top;anchors.bottomMargin:8
        contentWidth:Math.max(width,760)
        contentHeight:Math.max(height,80)
        boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.AutoFlickDirection
        interactive:contentWidth>width||contentHeight>height
        clip:interactive
        Row {
            id: layout
            width:Math.min(scroll.contentWidth,900);height:scroll.contentHeight
            x:(scroll.contentWidth-width)/2
            spacing:12
            SectionFrame {
                id: catalogSection
                objectName:"creationStationCatalog"
                width:155;height:layout.height
                inset:3;fillColor:Colors.black;fillOpacity:.45
                borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                GohuText {
                    id: catalogTitle
                    anchors.top:parent.top
                    width:parent.width;height:13
                    text:"CATALOG // "+draft.userCatalogLabel
                    color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
                }
                GohuText {
                    id: catalogStatus
                    objectName:"creationStationCatalogStatus"
                    anchors.bottom:parent.bottom
                    width:parent.width;height:12
                    text:catalogSection.addingSource?"CHOOSE SOURCE TO ADD":draft.catalogNotice.length ? draft.catalogNotice : draft.catalogReadState==="loading" ? "READING CATALOG…" : draft.catalogReadState==="unavailable"&&!draft.draftDirty ? "CATALOG UNAVAILABLE // ORIGINAL" : draft.catalogStateLabel
                    color:draft.draftDirty?Colors.orange:Colors.cyan;font.pixelSize:8;elide:Text.ElideRight
                }
                property bool addingSource:false
                ListView {
                    id: catalogList
                    objectName:"creationStationCatalogList"
                    anchors.top:catalogTitle.bottom;anchors.topMargin:2
                    anchors.bottom:catalogActions.top;anchors.bottomMargin:2
                    anchors.left:parent.left;anchors.right:parent.right
                    // Reserve physical track hit width plus an explicit
                    // sibling gap; it is never an overlay on row controls.
                    anchors.rightMargin:catalogRail.reservedExtent+3
                    model:draft.catalogEntries
                    function revealTarget() {
                        const index=draft.catalogEntries.findIndex(entry=>entry.key===draft.catalogTargetKey);
                        if(index>=0) {
                            forceLayout();
                            currentIndex=index;positionViewAtIndex(index,ListView.Contain);
                        }
                    }
                    // Coalesce owner/model changes into one component-owned
                    // reveal. A destroyed ListView cannot leave a JS closure
                    // referring to its deleted native object on the event queue.
                    Timer { id:catalogReveal; interval:0;repeat:false;onTriggered:catalogList.revealTarget() }
                    Component.onCompleted:catalogReveal.restart()
                    Connections {
                        target:draft
                        function onCatalogTargetKeyChanged(){catalogReveal.restart()}
                        function onCatalogEntriesChanged(){catalogReveal.restart()}
                    }
                    boundsBehavior:Flickable.StopAtBounds
                    clip:true
                    spacing:2
                    delegate: CreationStationKeyboardModeButton {
                        required property int index
                        required property var modelData
                        objectName:"creationStationCatalogEntry_"+modelData.key
                        width:catalogList.width;height:24
                        textOnly:true;bordered:false;labelFontSize:10
                        labelText:modelData.name
                        selected:draft.catalogTargetKey===modelData.key
                        activeFocusOnTab:visible&&enabled
                        Accessible.name:modelData.name+" // "+modelData.kind
                        onActiveFocusChanged:if(activeFocus) catalogList.positionViewAtIndex(index,ListView.Contain)
                        function choose() {
                            if(!draft.chooseCatalogEntry(modelData.key))return;
                            if(catalogSection.addingSource){
                                catalogSection.addingSource=false;
                                if(draft.addCatalogTarget())swatchReveal.restart();
                            } else if(draft.catalogTargetIsSource&&draft.loadCatalogTarget())swatchReveal.restart();
                        }
                        Keys.onReturnPressed:choose()
                        Keys.onSpacePressed:choose()
                        onTriggered:choose()
                        onWheel:wheel=>catalogRail.handleWheel(wheel)
                    }
                }
                CreationStationCatalogActions {
                    id:catalogActions
                    objectName:"creationStationPaletteCatalogActions"
                    anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:catalogStatus.top;anchors.bottomMargin:2
                    actionPrefix:"creationStationPaletteCatalog"
                    compact:catalogSection.height<125
                    newAvailable:!draft.loadoutBound&&!draft.draftDirty&&draft.gestureBefore===null
                    addCaption:catalogSection.addingSource?"Cancel":"Add"
                    addAvailable:!draft.loadoutBound&&draft.catalogTargetIsSource&&draft.gestureBefore===null
                    discardAvailable:draft.draftDirty&&draft.gestureBefore===null
                    loadAvailable:!draft.loadoutBound&&draft.catalogTargetIsSource&&!draft.draftDirty&&draft.gestureBefore===null
                    onNewRequested:{catalogSection.addingSource=false;if(draft.newPaletteDraft())swatchReveal.restart()}
                    onAddRequested:{if(catalogSection.addingSource)catalogSection.addingSource=false;else if(draft.draftDirty&&draft.catalogTargetKey!==draft.selectedCatalogKey){if(draft.addCatalogTarget())swatchReveal.restart()}else catalogSection.addingSource=true}
                    onDiscardRequested:{catalogSection.addingSource=false;if(draft.discardCatalogDraft())swatchReveal.restart()}
                    onLoadRequested:{catalogSection.addingSource=false;if(draft.loadCatalogTarget())swatchReveal.restart()}
                }
                NeonScrollBar {
                    id: catalogRail
                    objectName:"creationStationPaletteCatalogScrollbar"
                    flickable:catalogList
                    accountForContentOrigin:true
                    protectHandleDragFromAncestor:true
                    geometryMode:"viewport"
                    // Viewport mode normally paints INSIDE the ListView.
                    // This catalog owns a distinct sibling gutter instead.
                    x:catalogList.x+catalogList.width+3
                    y:catalogList.y
                    height:catalogList.height
                    preserveDragOffset:true
                    handleStyle:"star"
                    railColor:Colors.cyan
                    handleColor:Colors.magenta
                    visible:scrollable
                }
            }
            Item {
                id: pickerSection
                width: 180;height:layout.height
                CreationStationColorWheel {
                    id: picker
                    width:Math.min(118,pickerSection.height);height:width
                    anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
                    draft:pane.draft
                }
                Grid {
                    id: shapeGrid
                    anchors.left:picker.right;anchors.leftMargin:4
                    width:52;anchors.verticalCenter:parent.verticalCenter
                    columns:2;spacing:4
                    Repeater {
                        model:pane.shapes
                        ModeButton {
                            required property var modelData
                            id: shapeButton
                            objectName:"creationStationPickerShape_"+modelData.id
                            width:24;height:24
                            customArtwork:true
                            customPrimaryGlowSource: shapeIcon
                            primaryGlowHost: shapeIconSlot
                            labelGlowEnabled:false
                            bordered:false
                            labelText:modelData.label
                            Item {
                                id: shapeIconSlot
                                anchors.fill:parent
                                Image {
                                    id: shapeIcon
                                    readonly property bool artworkReady:status===Image.Ready
                                    objectName:"creationStationPickerIcon_"+shapeButton.modelData.id
                                    width:16;height:16
                                    anchors.centerIn:parent
                                    sourceSize:Qt.size(16,16)
                                    smooth:false
                                    source:"data:image/svg+xml;base64,"+Qt.btoa(PickerIcons.svg(shapeButton.modelData.id,String(shapeButton.primaryColor)))
                                }
                            }
                            QQC.ToolTip.visible: pointerInside && !pressed
                            QQC.ToolTip.delay: 650
                            QQC.ToolTip.text: modelData.label
                            selected:draft.pickerShape===modelData.id
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Accessible.name:modelData.label+" HSV field"
                            Keys.onReturnPressed:draft.selectShape(modelData.id)
                            Keys.onSpacePressed:draft.selectShape(modelData.id)
                            onTriggered:draft.selectShape(modelData.id)
                        }
                    }
                }
            }
            Column {
                id: hsvSection
                width:layout.width-pickerSection.width-catalogSection.width-pictureSection.width-3*layout.spacing
                anchors.verticalCenter:parent.verticalCenter
                spacing:2
                Row {
                    id:hsvHeader
                    width:parent.width;height:Math.min(20,Math.max(14,layout.height*.22));spacing:6
                    CreationStationColorSwatch {
                        objectName:"creationStationSelectedSwatchArt"
                        width:25;height:parent.height
                        paintStandaloneFace:true
                        ink:draft.selectedColor
                    }
                    GohuText {
                        objectName:"creationStationPaletteHex"
                        width:Math.max(0,parent.width-31-108-38);height:parent.height
                        text:pane.screenNotice!=="SAMPLE DESKTOP COLOR"?pane.screenNotice:draft.labelFor(draft.selectedRole)+" // "+draft.selectedHex+" // "+(draft.selectedIsExtra?"DRAFT SWATCH":(draft.sourceKind==="bundled" || draft.sourceKind==="picture")?"CORE ROLE":"CORE")
                        color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
                        verticalAlignment:Text.AlignVCenter
                    }
                    ActionButton {
                        id:screenPick
                        objectName:"creationStationScreenPick"
                        width:32;height:parent.height
                        label:pane.screenPicking?"STOP":"PICK";labelPixelSize:8
                        selected:pane.screenPicking
                        enabled:pane.screenPicking||draft.gestureBefore===null
                        Accessible.name:"Eyedropper: "+pane.screenNotice
                        QQC.ToolTip.visible:hovered
                        QQC.ToolTip.text:pane.screenNotice
                        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                        function activate(){if(pane.screenPicking)pane.settleScreenPick(1,"");else pane.startScreenPick()}
                        Keys.onReturnPressed:activate();Keys.onSpacePressed:activate()
                        onTriggered:activate()
                    }
                    ActionButton {
                        objectName:"creationStationResetSwatch"
                        width:42;height:parent.height
                        label:"RESET";labelPixelSize:8
                        enabled:draft.canResetSelected && draft.gestureBefore===null
                        opacity:enabled?1:.4
                        Accessible.name:"Reset selected swatch to its source color"
                        activeFocusOnTab:visible&&enabled
                        keyboardSelected:activeFocus
                        Keys.onReturnPressed:draft.resetSelectedSwatch()
                        Keys.onSpacePressed:draft.resetSelectedSwatch()
                        onTriggered:draft.resetSelectedSwatch()
                    }
                    ResizeButton {
                        // Compact Palette arrows use the existing opaque
                        // outline-safe face, never a filled sampled shadow.
                        washSafePerimeter:true;wideGlowEnabled:false
                        contentGlowBehindInk:true;contentGlowRadius:3
                        objectName:"creationStationUndoSwatch"
                        width:24;height:parent.height
                        direction:"left";decreaseAccentColor:Colors.red
                        enabled:draft.canUndoEdit;opacity:enabled?1:.4
                        Accessible.name:"Back: undo last Palette edit (Ctrl+Z)"
                        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                        Keys.onReturnPressed:draft.undoEdit()
                        Keys.onSpacePressed:draft.undoEdit()
                        onTriggered:draft.undoEdit()
                    }
                    ResizeButton {
                        washSafePerimeter:true;wideGlowEnabled:false
                        contentGlowBehindInk:true;contentGlowRadius:3
                        objectName:"creationStationRedoSwatch"
                        width:24;height:parent.height
                        direction:"right";increaseAccentColor:Colors.green
                        enabled:draft.canRedoEdit;opacity:enabled?1:.4
                        Accessible.name:"Forward: redo Palette edit (Alt+Z or Ctrl+Shift+Z)"
                        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                        Keys.onReturnPressed:draft.redoEdit()
                        Keys.onSpacePressed:draft.redoEdit()
                        onTriggered:draft.redoEdit()
                    }
                }
                Repeater {
                    model:pane.channels
                    Item {
                        id:channelRow
                        required property int index
                        required property string modelData
                        width:hsvSection.width;height:Math.max(18,Math.min(29,(layout.height-hsvHeader.height-3*hsvSection.spacing)/3))
                        GohuText {
                            objectName:"creationStationChannelLabel_"+channelRow.index
                            width:45;height:parent.height
                            text:modelData
                            color:Colors.white;font.pixelSize:9
                            verticalAlignment:Text.AlignVCenter
                        }
                        SelectorSlider {
                            objectName:"creationStationHsvSlider_"+index
                            x:90;width:Math.max(0,parent.width-90-53);height:parent.height
                            selectorProfile:"step";horizontalLayout:true
                            horizontalTrackInset:1
                            minimumValue:0;maximumValue:index===0?359:100
                            valueStep:1;currentValue:pane.channelValue(index)
                            showIndexReadout:false
                            responsiveHardware:true;responsiveThumbMinLength:9
                            accentColor:Colors.cyan
                            horizontalTrackGradientFill:false
                            horizontalTrackGradient: Gradient {
                                orientation:Gradient.Horizontal
                                GradientStop { position:0;color:pane.channelInk(index,0) }
                                GradientStop { position:1/6;color:pane.channelInk(index,1/6) }
                                GradientStop { position:2/6;color:pane.channelInk(index,2/6) }
                                GradientStop { position:.5;color:pane.channelInk(index,.5) }
                                GradientStop { position:4/6;color:pane.channelInk(index,4/6) }
                                GradientStop { position:5/6;color:pane.channelInk(index,5/6) }
                                GradientStop { position:1;color:pane.channelInk(index,1) }
                            }
                            Accessible.name:modelData+" draft color"
                            onValueRequested:value=>pane.setChannel(index,value)
                        }
                        ActionButton {
                            objectName:"creationStationChannel_"+channelRow.index+"_reset"
                            x:48;width:19;height:channelRow.height
                            label:"⟳";labelPixelSize:10;accentColor:Colors.white
                            enabled:draft.canResetChannel(channelRow.index)
                            opacity:enabled?1:.4
                            Accessible.name:"Reset "+pane.channels[channelRow.index]
                            activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                            Keys.onReturnPressed:draft.resetChannel(channelRow.index)
                            Keys.onSpacePressed:draft.resetChannel(channelRow.index)
                            onTriggered:draft.resetChannel(channelRow.index)
                        }
                        Repeater {
                            model:["undo","redo"]
                            ResizeButton {
                                washSafePerimeter:true;wideGlowEnabled:false
                                contentGlowBehindInk:true;contentGlowRadius:3
                                required property string modelData
                                objectName:"creationStationChannel_"+channelRow.index+"_"+modelData
                                x:modelData==="undo"?69:channelRow.width-51
                                width:19;height:channelRow.height
                                direction:modelData==="undo"?"left":"right"
                                decreaseAccentColor:Colors.red;increaseAccentColor:Colors.green
                                enabled:modelData==="undo"?draft.canUndoChannel(channelRow.index):draft.canRedoChannel(channelRow.index)
                                opacity:enabled?1:.4
                                Accessible.name:(modelData==="undo"?"Undo ":"Redo ")+pane.channels[channelRow.index]
                                activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                                function run() {
                                    if(modelData==="undo") draft.undoChannel(channelRow.index);
                                    else draft.redoChannel(channelRow.index);
                                }
                                Keys.onReturnPressed:run()
                                Keys.onSpacePressed:run()
                                onTriggered:run()
                            }
                        }
                        GohuText {
                            id:channelReadout
                            anchors.right:parent.right;width:29;height:parent.height
                            text:pane.channelValue(index)+(index===0?"°":"%")
                            color:Colors.cyan;font.pixelSize:9
                            horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                        }
                    }
                }
            }
            CreationStationPicturePalette {
                id:pictureSection
                enabled:!draft.loadoutBound
                width:155;height:layout.height
                draft:pane.draft
            }
        }
    }
}
