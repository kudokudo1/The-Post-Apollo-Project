import QtQuick
import "../components"
import "CreationStationScrollbarPolicy.js" as ScrollPolicy

Item {
    id: pane
    objectName: "creationStationUniversalPane"

    // An isolated visual authoring specimen. No owner, geometry router,
    // Hologram writer, clipboard or external action is reachable from here.
    readonly property var families: [
        {id:"close",label:"X / CLOSE",reference:"CrossCloseButton · 34 × 32"},
        {id:"size",label:"SIZE",reference:"ResizeCubeButton · 34 × 32"},
        {id:"help",label:"HELP / SOUL",reference:"WidgetChrome · SoulButton · 32 × 32"},
        {id:"mode",label:"MODE BUTTON",reference:"ModeButton · compact navigation rail · 78 × 28"},
        {id:"scrollbar",label:"SCROLLBAR",reference:"NeonScrollBar · bar handle 7 px"},
        {id:"trash",label:"TRASH",reference:"Trash · DockButton · 50 × 50"}
    ]
    property string selectedFamily: "close"
    property var paletteDraft:null
    property var stateDraft:({})
    signal stateDraftRequested(var value)
    property string selectedState:"idle"
    property string selectedPlane:"fill"
    readonly property var planes:selectedFamily==="scrollbar"?[]:
        selectedFamily==="size"?[{id:"fill",label:"FILL"},{id:"border",label:"BORDER"},{id:"rim",label:"RIM GLOW"}]:
        selectedFamily==="help"?[{id:"fill",label:"FILL"},{id:"border",label:"BORDER"},{id:"glow",label:"ICON GLOW"},{id:"rim",label:"RIM GLOW"}]:
        (selectedFamily==="mode"||selectedFamily==="trash")?[{id:"fill",label:"FILL"},{id:"border",label:"BORDER"},{id:"icon",label:"ICON / INK"},{id:"glow",label:"INK GLOW"},{id:"rim",label:"RIM GLOW"}]:
        [{id:"fill",label:"FILL"},{id:"border",label:"BORDER"},{id:"icon",label:"ICON / INK"},{id:"glow",label:"INK GLOW"}]
    readonly property var liveSpecimen:selectedFamily==="close"?close:selectedFamily==="size"?cube:
        selectedFamily==="help"?soul:selectedFamily==="mode"?mode:selectedFamily==="trash"?trash:null
    readonly property string authoredHex:stateDraft[selectedFamily]?.[selectedState]?.[selectedPlane] ?? ""
    readonly property string liveState:liveSpecimen?.authoredPaintState || "selected"
    function setStatePlaneColor(role) {
        if(!paletteDraft || !paletteDraft.swatchNames.includes(role) || !planes.some(p=>p.id===selectedPlane))return false;
        const hex=String(paletteDraft.colorFor(role));
        if(!/^#[0-9a-fA-F]{6}$/.test(hex))return false;
        const next=JSON.parse(JSON.stringify(stateDraft));
        if(!next[selectedFamily])next[selectedFamily]={};
        if(!next[selectedFamily][selectedState])next[selectedFamily][selectedState]={};
        next[selectedFamily][selectedState][selectedPlane]=hex;
        stateDraftRequested(next);
        return true;
    }
    function chooseState(value) { if(["idle","hover","press"].includes(value))selectedState=value; }
    function resetStates() {
        const next=JSON.parse(JSON.stringify(stateDraft));
        delete next[selectedFamily];
        stateDraftRequested(next);
    }
    function actualColor(plane) {
        const c=liveSpecimen;
        if(!c)return "";
        if(selectedFamily==="mode")return String(plane==="fill"?c.color:plane==="border"?c.border.color:
            plane==="icon"?c.primaryColor:plane==="rim"?c.perimeterGlowColor:c.primaryGlowColor);
        if(selectedFamily==="trash")return String(plane==="fill"?c.color:plane==="border"?c.activeBorderColor:
            plane==="icon"?c.foregroundColor:plane==="rim"?c.dockGlowColor:c.contentGlowColor);
        return String(plane==="fill"?c.fillColor:plane==="border"?c.activeBorderColor:
            plane==="icon"?c.foregroundColor:plane==="rim"?c.softGlowColor:c.contentGlowColor);
    }

    readonly property var scrollbarSettings:stateDraft.scrollbar??({})
    function scrollbarValue(key){return ScrollPolicy.value(scrollbarSettings,key);}
    function setScrollbarParameter(key,value){
        if(!ScrollPolicy.valid(key,value))return false;
        const next=JSON.parse(JSON.stringify(stateDraft));
        next.scrollbar=Object.assign({},next.scrollbar,{[key]:value});
        if(ScrollPolicy.defaults[key]===value)delete next.scrollbar[key];
        if(!Object.keys(next.scrollbar).length)delete next.scrollbar;
        stateDraftRequested(next);return true;
    }
    function resetScrollbarSettings(){
        const next=JSON.parse(JSON.stringify(stateDraft));delete next.scrollbar;
        stateDraftRequested(next);
        const sizes=Object.assign({},dimensions);delete sizes.scrollbar;dimensions=sizes;
    }
    property var dimensions: ({})
    property int closeRequests: 0
    property int resizeLevel: 1
    property bool resizeMenu: false
    property bool modeSelected: false
    property bool trashOpen: false
    property int trashRequests: 0
    function trashInk(state,plane,fallback) {return stateDraft.trash?.[state]?.[plane]??fallback;}
    readonly property int previewDimension: selectedFamily==="scrollbar"?scrollbarValue("barHandleWidth"):dimensions[selectedFamily] ?? referenceDimension
    readonly property int referenceDimension: selectedFamily==="close" ? 34
        : selectedFamily==="size" ? 34 : selectedFamily==="help" ? 32
        : selectedFamily==="mode" ? 78 : selectedFamily==="trash"?50:7
    readonly property string referenceText: families.find(f=>f.id===selectedFamily)?.reference ?? ""
    function choose(id) {
        if(!families.some(f=>f.id===id))return;
        selectedFamily=id;
        if(!planes.some(p=>p.id===selectedPlane))selectedPlane="fill";
    }
    function adjust(delta) {
        const min=selectedFamily==="scrollbar"?3:selectedFamily==="mode"?48:24;
        const max=selectedFamily==="scrollbar"?14:selectedFamily==="mode"?144:64;
        const next=Math.min(max,Math.max(min,previewDimension+delta));
        if(selectedFamily==="scrollbar"){setScrollbarParameter("barHandleWidth",next);return;}
        dimensions=Object.assign({},dimensions,{[selectedFamily]:next});
    }
    function resetDimension() {
        if(selectedFamily==="scrollbar"){setScrollbarParameter("barHandleWidth",ScrollPolicy.defaults.barHandleWidth);return;}
        let next=Object.assign({},dimensions);
        delete next[selectedFamily];
        dimensions=next;
    }
    Flickable {
        id: rail
        objectName:"creationStationUniversalFamilyRail"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:28
        contentWidth:Math.max(width,pane.families.length*98+(pane.families.length-1)*5)
        contentHeight:height
        clip:true
        boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.HorizontalFlick
        interactive:contentWidth>width
        Row {
            width:rail.contentWidth;height:rail.height;spacing:5
            Repeater {
                model:pane.families
                ModeButton {
                    required property var modelData
                    objectName:"creationStationUniversalFamily_"+modelData.id
                    width:(rail.contentWidth-(pane.families.length-1)*5)/pane.families.length;height:rail.height
                    textOnly:true;labelText:modelData.label;labelFontSize:10
                    selected:pane.selectedFamily===modelData.id
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:modelData.label
                    onActiveFocusChanged:if(activeFocus) {
                        if(x<rail.contentX)rail.contentX=x;
                        else if(x+width>rail.contentX+rail.width)rail.contentX=x+width-rail.width;
                    }
                    Keys.onReturnPressed:pane.choose(modelData.id)
                    Keys.onSpacePressed:pane.choose(modelData.id)
                    onTriggered:pane.choose(modelData.id)
                }
            }
        }
    }
    Flickable {
        id: work
        objectName:"creationStationUniversalWorkspace"
        anchors.top:rail.bottom;anchors.topMargin:8
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        anchors.rightMargin:workRail.reservedExtent+2
        contentWidth:Math.max(width,470)
        contentHeight:Math.max(height,pane.selectedFamily==="scrollbar"?222:350,
            controlColumn.implicitHeight+16+(stateRail.visible?stateRail.height+9:0))
        clip:true;boundsBehavior:Flickable.StopAtBounds
        interactive:contentWidth>width||contentHeight>height
        flickableDirection:Flickable.AutoFlickDirection
        Row {
            width:work.contentWidth;height:work.contentHeight;spacing:8
            SectionFrame {
                width:(parent.width-parent.spacing)*.60;height:parent.height
                inset:8;fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35
                GohuText {
                    id: reference
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    text:pane.referenceText;font.pixelSize:10;color:Colors.white
                    elide:Text.ElideRight
                }
                Item {
                    id: specimen
                    objectName:"creationStationUniversalSpecimen"
                    anchors.top:reference.bottom;anchors.topMargin:8
                    anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:readback.top;anchors.bottomMargin:5
                    CrossCloseButton {
                        id: close
                        authoredStateColors:pane.stateDraft.close ?? null
                        objectName:"creationStationUniversalCloseSpecimen"
                        visible:pane.selectedFamily==="close"
                        anchors.centerIn:parent
                        width:pane.dimensions.close ?? implicitWidth
                        // Match ordinary WidgetChrome managed header exactly.
                        useStandardActionFace:true
                        washSafePerimeter:true
                        onCloseRequested:pane.closeRequests++
                    }
                    ResizeCubeButton {
                        id: cube
                        authoredStateColors:pane.stateDraft.size ?? null
                        objectName:"creationStationUniversalSizeSpecimen"
                        visible:pane.selectedFamily==="size"
                        anchors.centerIn:parent
                        width:pane.dimensions.size ?? implicitWidth
                        managementEnabled:true
                        onResizeStepRequested:delta=>pane.resizeLevel=Math.max(0,Math.min(2,pane.resizeLevel+delta))
                        onMenuRequested:pane.resizeMenu=!pane.resizeMenu
                    }
                    SoulButton {
                        id: soul
                        authoredStateColors:pane.stateDraft.help ?? null
                        objectName:"creationStationUniversalHelpSpecimen"
                        visible:pane.selectedFamily==="help"
                        anchors.centerIn:parent
                        width:pane.dimensions.help ?? 32
                        contextId:"creation-station-universal-specimen"
                    }
                    ModeButton {
                        id: mode
                        authoredStateColors:pane.stateDraft.mode ?? null
                        objectName:"creationStationUniversalModeSpecimen"
                        anchors.centerIn:parent
                        visible:pane.selectedFamily==="mode"
                        width:pane.dimensions.mode ?? 78;height:28
                        textOnly:true;labelText:"MODE";labelFontSize:10
                        selected:pane.modeSelected
                        onTriggered:pane.modeSelected=!pane.modeSelected
                    }
                    // Exact Trash dock visual source (modules/Trash.qml):
                    // real shared DockButton, monochrome recycle mark, green
                    // chassis and Omnitrix icon glow. Never instantiate its
                    // destructive owner or invoke any actual trash operation.
                    DockButton {
                        id:trash
                        objectName:"creationStationUniversalTrashSpecimen"
                        visible:pane.selectedFamily==="trash"
                        anchors.centerIn:parent
                        width:pane.dimensions.trash??50;height:width;radius:width/100
                        acceptedButtons:Qt.LeftButton
                        open:pane.trashOpen
                        readonly property string authoredPaintState:open?"open":pressed?"press":hovered?"hover":"idle"
                        borderEnabled:true
                        closedFillColor:pane.trashInk(pressed?"press":hovered?"hover":"idle","fill",Colors.black)
                        normalBorderColor:pane.trashInk("idle","border",Colors.white)
                        hoverBorderColor:pane.trashInk("hover","border",Colors.orange)
                        pressedBorderColor:pane.trashInk("press","border",Colors.magenta)
                        normalForegroundColor:pane.trashInk("idle","icon",Colors.white)
                        hoverForegroundColor:pane.trashInk("hover","icon",Colors.white)
                        pressedForegroundColor:pane.trashInk("press","icon",Colors.white)
                        openForegroundColor:Colors.magenta
                        normalContentGlowColor:pane.trashInk("idle","glow",Colors.omnitrix)
                        hoverContentGlowColor:pane.trashInk("hover","glow",Colors.omnitrix)
                        pressedContentGlowColor:pane.trashInk("press","glow",Colors.omnitrix)
                        normalDockGlowColor:pane.trashInk("idle","rim",Colors.green)
                        hoverDockGlowColor:pane.trashInk("hover","rim",Colors.green)
                        pressedDockGlowColor:pane.trashInk("press","rim",Colors.green)
                        openFillColor:Colors.yellow
                        openGlowColor:Colors.magenta
                        contentGlowSource:trashGlyph
                        Accessible.name:"Trash visual specimen; local toggle only"
                        Text {
                            id:trashGlyph
                            objectName:"creationStationUniversalTrashGlyph"
                            anchors.centerIn:parent
                            text:"♻︎";textFormat:Text.PlainText
                            font.pixelSize:Math.max(1,Math.round(trash.width*35/50))
                            color:trash.foregroundColor
                        }
                        onLeftClicked:{pane.trashOpen=!pane.trashOpen;pane.trashRequests++}
                    }
                    Item {
                        id: scrollPreview
                        objectName:"creationStationUniversalScrollSpecimen"
                        visible:pane.selectedFamily==="scrollbar"
                        anchors.fill:parent;anchors.margins:6
                        Flickable {
                            id: scrollContents
                            objectName:"creationStationUniversalScrollContents"
                            anchors.fill:parent;anchors.rightMargin:scrollBar.reservedExtent+2
                            contentWidth:width;contentHeight:scrollRows.height
                            clip:true;boundsBehavior:Flickable.StopAtBounds
                            Column {
                                id:scrollRows
                                width:scrollContents.width
                                Repeater {
                                    model:64
                                    GohuText {
                                        required property int index
                                        width:scrollRows.width;height:20
                                        text:"ROW "+(index+1);color:Colors.white;font.pixelSize:10
                                    }
                                }
                            }
                        }
                        NeonScrollBar {
                            id: scrollBar
                            objectName:"creationStationUniversalScrollBar"
                            flickable:scrollContents
                            geometryHost:scrollPreview
                            barHandleWidth:pane.scrollbarValue("barHandleWidth")
                            barAreaWidth:Math.max(10,barHandleWidth+3,railWidth+3)
                            starAreaWidth:Math.max(16,starHandleSize+3,railWidth+3)
                            railWidth:pane.scrollbarValue("railWidth")
                            railRadius:pane.scrollbarValue("railRadius")
                            railOpacity:pane.scrollbarValue("railOpacity")/100
                            railBorderWidth:pane.scrollbarValue("railBorderWidth")
                            railGlowEnabled:pane.scrollbarValue("railGlowEnabled")
                            railColor:pane.scrollbarSettings.railColor??Colors.cyan
                            railBorderColor:pane.scrollbarSettings.railBorderColor??railColor
                            railGlowColor:pane.scrollbarSettings.railGlowColor??railColor
                            handleStyle:pane.scrollbarValue("handleStyle")
                            starSceneGraphRenderer:true
                            barHandleRadius:pane.scrollbarValue("barHandleRadius")
                            minimumHandleHeight:pane.scrollbarValue("minimumHandleHeight")
                            maximumBarHandleHeight:pane.scrollbarValue("maximumBarHandleHeight")
                            starHandleSize:pane.scrollbarValue("starHandleSize")
                            handleOpacity:pane.scrollbarValue("handleOpacity")/100
                            handleBorderWidth:pane.scrollbarValue("handleBorderWidth")
                            handleGlowEnabled:pane.scrollbarValue("handleGlowEnabled")
                            handleColor:pane.scrollbarSettings.handleColor??Colors.magenta
                            handleBorderColor:pane.scrollbarSettings.handleBorderColor??handleColor
                            pressedHandleColor:pane.scrollbarSettings.pressedHandleColor??handleColor
                            boxTopInset:pane.scrollbarValue("boxTopInset")
                            boxBottomInset:pane.scrollbarValue("boxBottomInset")
                            trackClickMode:pane.scrollbarValue("trackClickMode")
                            clickToJump:pane.scrollbarValue("clickToJump")
                            interactive:pane.scrollbarValue("interactive")
                            keyboardEnabled:pane.scrollbarValue("keyboardEnabled")
                            wheelEnabled:pane.scrollbarValue("wheelEnabled")
                            captureNestedPaneWheel:interactive&&wheelEnabled
                            protectHandleDragFromAncestor:true
                            preserveDragOffset:pane.scrollbarValue("preserveDragOffset")
                            wheelStep:pane.scrollbarValue("wheelStep")
                            useSystemScrollSensitivity:pane.scrollbarValue("useSystemScrollSensitivity")
                            reverseWheelDirection:pane.scrollbarValue("reverseWheelDirection")
                            interactionStyle:pane.scrollbarValue("interactionStyle")
                            pressedHandleScale:pane.scrollbarValue("pressedHandleScale")/100
                        }
                    }
                }
                GohuText {
                    id:readback
                    objectName:"creationStationUniversalReadback"
                    anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                    text:pane.selectedFamily==="close"?"LOCAL CLOSE REQUESTS // "+pane.closeRequests
                        :pane.selectedFamily==="size"?"LOCAL LEVEL // "+pane.resizeLevel+(pane.resizeMenu?" · MENU REQUESTED":"")
                        :pane.selectedFamily==="help"?(soul.pinned?"HELP PINNED":"HELP PREVIEW // "+(soul.informationOpen?"OPEN":"CLOSED"))
                        :pane.selectedFamily==="mode"?"LOCAL MODE // "+(pane.modeSelected?"SELECTED":"IDLE")
                        :pane.selectedFamily==="trash"?"LOCAL TRASH // "+(pane.trashOpen?"OPEN":"CLOSED")+" · "+pane.trashRequests+" TOGGLES"
                        :"LOCAL SCROLL // "+Math.round(scrollContents.contentY)
                    font.pixelSize:10;color:Colors.cyan
                    elide:Text.ElideRight
                }
            }
            SectionFrame {
                id: controlFrame
                objectName:"creationStationUniversalControlSquare"
                width:(parent.width-parent.spacing)*.40;height:parent.height
                inset:8;fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35
                readonly property bool stateEditing:pane.selectedFamily!=="scrollbar"
                Column {
                    id:controlColumn
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    spacing:6
                    GohuText {text:"UNIVERSAL // DRAFT";font.pixelSize:11;color:Colors.white}
                    // Parts select the visual plane; the immediately
                    // following palette supplies its color. One horizontal
                    // rail at every size, not a wrapping grid.
                    Column {
                        objectName:"creationStationUniversalParts"
                        visible:controlFrame.stateEditing;width:parent.width;spacing:4
                        GohuText {text:"PARTS";font.pixelSize:10;color:Colors.white}
                        Item {
                            id:partsHost
                            objectName:"creationStationUniversalPartsHost"
                            width:parent.width;height:24+partsScroll.reservedExtent+2
                            Flickable {
                                id:partsRail
                                objectName:"creationStationUniversalPartsRail"
                                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                                height:24;clip:true
                                readonly property int count:pane.planes.length
                                contentWidth:Math.max(width,count*72+Math.max(0,count-1)*4)
                                contentHeight:height;interactive:contentWidth>width
                                boundsBehavior:Flickable.StopAtBounds
                                flickableDirection:Flickable.HorizontalFlick
                                Row {
                                    objectName:"creationStationUniversalPartsGrid"
                                    width:partsRail.contentWidth;height:partsRail.height;spacing:4
                                    Repeater {
                                        model:pane.planes
                                        ModeButton {
                                            required property var modelData
                                            objectName:"creationStationUniversalPlane_"+modelData.id
                                            width:(partsRail.contentWidth-Math.max(0,partsRail.count-1)*4)/Math.max(1,partsRail.count)
                                            height:24;textOnly:true;labelText:modelData.label;labelFontSize:9
                                            selected:pane.selectedPlane===modelData.id
                                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                            Accessible.name:modelData.label+" part"
                                            onActiveFocusChanged:if(activeFocus){
                                                if(x<partsRail.contentX)partsRail.contentX=x;
                                                else if(x+width>partsRail.contentX+partsRail.width)partsRail.contentX=x+width-partsRail.width;
                                            }
                                            Keys.onReturnPressed:pane.selectedPlane=modelData.id
                                            Keys.onSpacePressed:pane.selectedPlane=modelData.id
                                            onTriggered:pane.selectedPlane=modelData.id
                                            onWheel:wheel=>partsScroll.handleWheel(wheel)
                                        }
                                    }
                                }
                                Connections {
                                    target:pane
                                    function onSelectedFamilyChanged(){partsRail.contentX=0}
                                }
                            }
                            NeonScrollBar {
                                id:partsScroll
                                objectName:"creationStationUniversalPartsScrollbar"
                                flickable:partsRail;geometryMode:"box";geometryHost:partsHost
                                orientation:Qt.Horizontal;horizontalWheelMode:"convert"
                                handleStyle:"bar";barAreaWidth:6;barHandleWidth:5;railWidth:2
                                railColor:Colors.cyan;handleColor:Colors.magenta;visible:scrollable
                            }
                        }
                    }
                    // Color directly under Parts; reserve its own gutter.
                    Item {
                        id:inkHost
                        objectName:"creationStationUniversalPaletteHost"
                        width:parent.width;height:visible?32+inkScroll.reservedExtent+2:0
                        visible:controlFrame.stateEditing
                        Flickable {
                            id:inkRail
                            objectName:"creationStationUniversalPaletteRail"
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            height:32;clip:true
                            contentWidth:Math.max(width,(pane.paletteDraft?.swatchNames.length??0)*36-2)
                            contentHeight:height;interactive:contentWidth>width
                            boundsBehavior:Flickable.StopAtBounds
                            flickableDirection:Flickable.HorizontalFlick
                            Row {
                                width:inkRail.contentWidth;height:inkRail.height;spacing:2
                                Repeater {
                                    model:pane.paletteDraft?.swatchNames??[]
                                    ActionButton {
                                        id:inkButton
                                        required property string modelData
                                        objectName:"creationStationUniversalInk_"+modelData
                                        width:34;height:32
                                        label:"";showLabel:false;contentGlowEnabled:false
                                        readonly property color ink:pane.paletteDraft.colorFor(modelData)
                                        idleFillColor:swatch.faceFill
                                        Accessible.name:pane.paletteDraft.labelFor(modelData)
                                        activeFocusOnTab:visible&&enabled
                                        onActiveFocusChanged:if(activeFocus) {
                                            if(x<inkRail.contentX)inkRail.contentX=x;
                                            else if(x+width>inkRail.contentX+inkRail.width)inkRail.contentX=x+width-inkRail.width;
                                        }
                                        Keys.onReturnPressed:pane.setStatePlaneColor(modelData)
                                        Keys.onSpacePressed:pane.setStatePlaneColor(modelData)
                                        onLeftClicked:pane.setStatePlaneColor(modelData)
                                        onWheel:wheel=>inkScroll.handleWheel(wheel)
                                        CreationStationColorSwatch {
                                            id:swatch
                                            anchors.fill:parent;anchors.margins:2
                                            ink:inkButton.ink
                                        }
                                    }
                                }
                            }
                        }
                        NeonScrollBar {
                            id:inkScroll
                            objectName:"creationStationUniversalPaletteScrollbar"
                            flickable:inkRail;geometryMode:"box";geometryHost:inkHost
                            orientation:Qt.Horizontal;horizontalWheelMode:"convert"
                            handleStyle:"bar";barAreaWidth:6;barHandleWidth:5;railWidth:2
                            railColor:Colors.cyan;handleColor:Colors.magenta;visible:scrollable
                        }
                    }
                    GohuText {
                        text:pane.selectedFamily==="scrollbar"?"BAR HANDLE WIDTH // "+pane.previewDimension+" px"
                            :"WIDTH // "+pane.previewDimension+" px"
                        font.pixelSize:10;color:Colors.yellow
                    }
                    Row {
                        objectName:"creationStationUniversalDimensionRail"
                        width:parent.width;spacing:5;height:28
                        Repeater {
                            model:[{id:"minus",text:"−",delta:-1},{id:"plus",text:"+",delta:1}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationUniversalDimension_"+modelData.id
                                width:(parent.width-5)/2;height:28;textOnly:true;labelText:modelData.text;labelFontSize:20
                                activeFocusOnTab:visible&&enabled
                                keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Accessible.name:modelData.delta>0?"Increase specimen width":"Decrease specimen width"
                                Keys.onReturnPressed:pane.adjust(modelData.delta)
                                Keys.onSpacePressed:pane.adjust(modelData.delta)
                                onTriggered:pane.adjust(modelData.delta)
                                onWheel:wheel=>workRail.handleWheel(wheel)
                            }
                        }
                    }
                    ModeButton {
                        objectName:"creationStationUniversalReset"
                        width:parent.width;height:28;textOnly:true;labelText:"RESET REFERENCE"
                        labelFontSize:10
                        activeFocusOnTab:visible&&enabled
                        keyboardActive:activeFocus;keyboardSelected:activeFocus
                        Keys.onReturnPressed:pane.resetDimension()
                        Keys.onSpacePressed:pane.resetDimension()
                        onTriggered:pane.resetDimension()
                        onWheel:wheel=>workRail.handleWheel(wheel)
                    }
                    CreationStationScrollbarControls {
                        visible:pane.selectedFamily==="scrollbar"
                        width:parent.width;settings:pane.scrollbarSettings
                        paletteDraft:pane.paletteDraft;specimen:scrollBar
                        onParameterRequested:(key,value)=>pane.setScrollbarParameter(key,value)
                        onResetRequested:pane.resetScrollbarSettings()
                    }
                    Column {
                        objectName:"creationStationUniversalStateReadbackControls"
                        visible:controlFrame.stateEditing;width:parent.width;spacing:4
                        GohuText {
                            width:parent.width;elide:Text.ElideRight
                            text:"DRAFT "+(pane.authoredHex||"REFERENCE")+" // LIVE "+pane.liveState.toUpperCase()+" "+pane.actualColor(pane.selectedPlane)
                            color:Colors.cyan;font.pixelSize:9
                        }
                        ModeButton {
                            objectName:"creationStationUniversalResetStates"
                            width:parent.width;height:26;textOnly:true;labelText:"RESET STATES";labelFontSize:10
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Keys.onReturnPressed:pane.resetStates()
                            Keys.onSpacePressed:pane.resetStates()
                            onTriggered:pane.resetStates()
                            onWheel:wheel=>workRail.handleWheel(wheel)
                        }
                    }
                    GohuText {
                        width:parent.width;wrapMode:Text.WordWrap
                        text:pane.selectedFamily==="size"?"Fixed multicolor cube ink / SVG glow. Other channels are local preview only.":pane.selectedFamily==="help"?"Fixed Soul SVG artwork; editable actual glow. Local preview only.":pane.selectedFamily==="trash"?"Actual Trash dock visual. Idle/Hover/Press colors are local drafts; click toggles the Open reference only. No trash, restore or burn actions.":"Actual shared controls. Local preview only. No global Apply or saved look coverage yet."
                        font.pixelSize:10;color:Colors.cyan
                    }
                }
                // This is the control square's own bottom rail, not the
                // Machine/Magick navigation. State selects an interaction
                // phase for every part above; it is not itself a part.
                Rectangle {
                    anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:stateRail.top;anchors.bottomMargin:4
                    height:1;color:Colors.white;opacity:.35;visible:stateRail.visible
                }
                Row {
                    id:stateRail
                    objectName:"creationStationUniversalStateRail"
                    visible:controlFrame.stateEditing
                    anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                    height:26;spacing:4
                    Repeater {
                        model:[{id:"idle",label:"IDLE"},{id:"hover",label:"HOVER"},{id:"press",label:"PRESS"}]
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationUniversalState_"+modelData.id
                            width:(parent.width-8)/3;height:26;textOnly:true;labelText:modelData.label;labelFontSize:10
                            selected:pane.selectedState===modelData.id
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Keys.onReturnPressed:pane.chooseState(modelData.id)
                            Keys.onSpacePressed:pane.chooseState(modelData.id)
                            onTriggered:pane.chooseState(modelData.id)
                            onWheel:wheel=>workRail.handleWheel(wheel)
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:workRail
        objectName:"creationStationUniversalWorkspaceScrollbar"
        flickable:work;geometryMode:"box";geometryHost:pane
        handleStyle:"bar";visible:scrollable
        railColor:Colors.cyan;handleColor:Colors.magenta
    }
}
