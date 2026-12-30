import QtQuick
import "../components"
import "CreationStationScrollbarPolicy.js" as ScrollPolicy
import "CreationStationButtonPolicy.js" as ButtonPolicy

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
    property var historyOwner:null
    signal dimensionsRequested(var value)
    function assignDimensions(value){if(historyOwner)dimensionsRequested(value);else dimensions=value;}
    property string selectedState:"idle"
    readonly property bool hasIconEditor:selectedFamily!=="scrollbar"
    property string importFamily:""
    function chooseImport(){
        if(!hasIconEditor||iconCatalog.picking)return false;
        importFamily=selectedFamily;
        return iconCatalog.choose();
    }
    CreationStationIconDraft {id:iconBrowser}
    function iconFor(family){return stateDraft[family]?.iconAssignment??null;}
    function assignIcon(){
        if(!hasIconEditor||!iconCatalog.assignable)return false;
        const record=iconBrowser.importedSelected
            ?{kind:"png",receipt:JSON.parse(JSON.stringify(iconBrowser.importedIcon))}
            :{kind:"catalog",id:iconBrowser.selectedId};
        const next=JSON.parse(JSON.stringify(stateDraft));
        next[selectedFamily]=Object.assign({},next[selectedFamily],{iconAssignment:record});
        if(JSON.stringify(next)===JSON.stringify(stateDraft))return true;
        stateDraftRequested(next);return true;
    }
    function clearIcon(){
        if(!iconFor(selectedFamily))return false;
        const next=JSON.parse(JSON.stringify(stateDraft));
        delete next[selectedFamily].iconAssignment;
        if(!Object.keys(next[selectedFamily]).length)delete next[selectedFamily];
        stateDraftRequested(next);return true;
    }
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
    function buttonPaint(family){
        const map=stateDraft[family];
        if(!map)return null;
        const result={};for(const key of ["idle","hover","press"])if(map[key])result[key]=map[key];
        return Object.keys(result).length?result:null;
    }
    function resetStates() {
        const next=JSON.parse(JSON.stringify(stateDraft));
        const retained=Object.assign({},next[selectedFamily]);
        for(const key of ["idle","hover","press"])delete retained[key];
        delete next[selectedFamily];
        if(Object.keys(retained).length)next[selectedFamily]=retained;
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
        const sizes=Object.assign({},dimensions);delete sizes.scrollbar;if(dimensions.scrollbar!==undefined)assignDimensions(sizes);
    }
    property bool buttonMechanicsExpanded:false
    readonly property var buttonMechanics:stateDraft[selectedFamily]?.mechanics??({})
    property var buttonEvents:({})
    readonly property var selectedButtonEvents:buttonEvents[selectedFamily]??({})
    function buttonValue(family,key){return ButtonPolicy.value(stateDraft[family]?.mechanics,family,key);}
    function setButtonParameter(key,value){
        if(!ButtonPolicy.valid(selectedFamily,key,value))return false;
        const next=JSON.parse(JSON.stringify(stateDraft));
        if(!next[selectedFamily])next[selectedFamily]={};
        const values=Object.assign({},next[selectedFamily].mechanics,{[key]:value});
        if(ButtonPolicy.defaultValue(selectedFamily,key)===value)delete values[key];
        if(Object.keys(values).length)next[selectedFamily].mechanics=values;
        else delete next[selectedFamily].mechanics;
        if(!Object.keys(next[selectedFamily]).length)delete next[selectedFamily];
        stateDraftRequested(next);return true;
    }
    function resetButtonMechanics(){
        const next=JSON.parse(JSON.stringify(stateDraft));
        if(next[selectedFamily]){
            delete next[selectedFamily].mechanics;
            if(!Object.keys(next[selectedFamily]).length)delete next[selectedFamily];
        }
        stateDraftRequested(next);
    }
    function buttonHeight(family,width,reference){
        const shape=buttonValue(family,"shape");
        return shape==="square"||shape==="circle"?width:buttonValue(family,"height")??reference;
    }
    function buttonRadius(family,width,height,reference){
        const shape=buttonValue(family,"shape");
        return shape==="square"?0:shape==="circle"?Math.min(width,height)/2:
            shape==="rounded"?Math.min(Math.min(width,height)/2,buttonValue(family,"radius")):reference;
    }
    // The enlarged actual instrument uses the same authored physical
    // dimensions and mechanics. Its small reference below is a local native
    // grab at those dimensions rather than a second independent control.
    readonly property real specimenZoom:hasIconEditor&&liveSpecimen
        ?Math.max(1,Math.min(3,(normalSpecimenHost.width-14)/Math.max(1,liveSpecimen.width),
            (normalSpecimenHost.height-14)/Math.max(1,liveSpecimen.height))):1
    function buttonScale(family,pressed,hovered){
        return (pressed?buttonValue(family,"pressScale"):hovered?buttonValue(family,"hoverScale"):100)/100;
    }
    function buttonReference(family){return buttonValue(family,"activationPolicy")==="reference";}
    function recordButtonEvent(event){
        if(selectedFamily==="scrollbar"||!liveSpecimen)return;
        const events=Object.assign({},selectedButtonEvents);
        events[event]=(events[event]??0)+1;
        buttonEvents=Object.assign({},buttonEvents,{[selectedFamily]:events});
    }
    Connections {
        target:pane.liveSpecimen;ignoreUnknownSignals:true
        function onPressedChanged(){pane.recordButtonEvent(pane.liveSpecimen.pressed?"press":"release")}
        function onLeftClicked(){if(pane.selectedFamily!=="mode")pane.recordButtonEvent("click")}
        function onTriggered(){if(pane.selectedFamily==="mode")pane.recordButtonEvent("click")}
        function onLeftHeld(){pane.recordButtonEvent("hold")}
        function onLeftDoubleClicked(){pane.recordButtonEvent("double")}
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
        if(iconFor(id)?.kind==="catalog")iconBrowser.selectIcon(iconFor(id).id);
        if(!planes.some(p=>p.id===selectedPlane))selectedPlane="fill";
    }
    function adjust(delta) {
        const min=selectedFamily==="scrollbar"?3:selectedFamily==="mode"?48:24;
        const max=selectedFamily==="scrollbar"?14:selectedFamily==="mode"?144:64;
        const next=Math.min(max,Math.max(min,previewDimension+delta));
        if(selectedFamily==="scrollbar"){setScrollbarParameter("barHandleWidth",next);return;}
        assignDimensions(Object.assign({},dimensions,{[selectedFamily]:next}));
    }
    function resetDimension() {
        if(selectedFamily==="scrollbar"){setScrollbarParameter("barHandleWidth",ScrollPolicy.defaults.barHandleWidth);return;}
        let next=Object.assign({},dimensions);
        delete next[selectedFamily];
        assignDimensions(next);
    }
    CreationStationEditorHistoryButtons {
        id:universalHistory;namePrefix:"creationStationUniversalHistory";owner:pane.historyOwner
        visible:!!pane.historyOwner;anchors.right:parent.right;anchors.top:parent.top;height:28
    }
    Flickable {
        id: rail
        objectName:"creationStationUniversalFamilyRail"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:universalHistory.visible?universalHistory.left:parent.right;anchors.rightMargin:4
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
        anchors.bottomMargin:workHorizontal.reservedExtent+2
        contentWidth:Math.max(width,pane.hasIconEditor?550:470)
        contentHeight:Math.max(height,pane.selectedFamily==="scrollbar"?222:350,
            controlColumn.implicitHeight+16+(stateRail.visible?stateRail.height+9:0))
        clip:true;boundsBehavior:Flickable.StopAtBounds
        interactive:contentWidth>width||contentHeight>height
        flickableDirection:Flickable.AutoFlickDirection
        // Focus in a nested catalog/paint rail must reveal the owner's
        // horizontally clipped part of the central workspace as well.
        function revealFocused(item){
            if(!item)return;
            let owner=item;
            while(owner&&owner!==contentItem)owner=owner.parent;
            if(!owner)return;
            const p=item.mapToItem(work,0,0),q=item.mapToItem(work,item.width,item.height);
            if(p.x<0)contentX=Math.max(0,contentX+p.x);
            else if(q.x>width)contentX=Math.max(0,Math.min(contentWidth-width,contentX+q.x-width));
            if(p.y<0)contentY=Math.max(0,contentY+p.y);
            else if(q.y>height)contentY=Math.max(0,Math.min(contentHeight-height,contentY+q.y-height));
        }
        Connections {
            target:pane.Window.window
            function onActiveFocusItemChanged(){
                const item=pane.Window.window?.activeFocusItem;
                Qt.callLater(()=>work.revealFocused(item));
            }
        }
        Row {
            width:work.contentWidth;height:work.contentHeight;spacing:8
            readonly property real availableWidth:width-spacing*(pane.hasIconEditor?2:1)-(pane.hasIconEditor?iconCatalog.width:0)
            CreationStationIconCatalog {
                id:iconCatalog
                visible:pane.hasIconEditor
                width:Math.max(152,Math.min(240,parent.width*.23))
                height:Math.min(parent.height,Math.max(220,work.height))
                draft:iconBrowser;contextualMode:true
                appliedSourceId:pane.iconFor(pane.selectedFamily)?.id??""
                onSourceChosen:pane.assignIcon()
                onImportAccepted:{
                    if(pane.importFamily===pane.selectedFamily&&pane.hasIconEditor)pane.assignIcon();
                    else iconBrowser.importNotice="BUTTON CHANGED // NOT ASSIGNED";
                    pane.importFamily="";
                }
            }
            SectionFrame {
                id:specimenFrame
                width:pane.hasIconEditor?parent.availableWidth*.40:parent.availableWidth*.60;height:pane.hasIconEditor?Math.min(parent.height,Math.max(240,work.height)):parent.height
                inset:8;fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35
                GohuText {
                    id: reference
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    text:pane.referenceText;font.pixelSize:10;color:Colors.white
                    elide:Text.ElideRight
                }
                Item {
                    id:normalSpecimenHost
                    anchors.top:reference.bottom;anchors.topMargin:8
                    anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:pane.hasIconEditor?smallReference.top:readback.top;anchors.bottomMargin:5
                }
                Item {
                    id:smallReference
                    visible:pane.hasIconEditor
                    anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:readback.top;anchors.bottomMargin:5
                    height:visible?Math.max(42,(pane.liveSpecimen?.height??32)+18):0
                    GohuText {
                        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:12
                        text:"ACTUAL SIZE // "+Math.round(pane.liveSpecimen?.width??0)+" × "+Math.round(pane.liveSpecimen?.height??0)
                        color:Colors.cyan;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter
                    }
                    CreationStationButtonReferencePreview {
                        objectName:"creationStationUniversalReference"
                        anchors.top:parent.top;anchors.topMargin:14
                        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                        sourceItem:pane.hasIconEditor?pane.liveSpecimen:null
                        appearanceRevision:[pane.stateDraft,pane.dimensions,pane.liveState,pane.modeSelected,pane.trashOpen,
                            assignedClose.ready,assignedSize.ready,assignedHelp.ready,assignedMode.ready,assignedTrash.ready]
                    }
                }
                Item {
                    id: specimen
                    objectName:"creationStationUniversalSpecimen"
                    parent:normalSpecimenHost
                    anchors.fill:parent
                    scale:pane.specimenZoom
                    CrossCloseButton {
                        id: close
                        authoredStateColors:pane.buttonPaint("close")
                        objectName:"creationStationUniversalCloseSpecimen"
                        showLabel:!pane.iconFor("close")
                        contentGlowSource:pane.iconFor("close")?assignedClose:labelItem
                        CreationStationAssignedIcon {
                            id:assignedClose
                            objectName:"creationStationUniversalAssignedIcon_close"
                            anchors.centerIn:parent
                            width:Math.max(1,Math.min(parent.width,parent.height)*.72);height:width
                            record:pane.iconFor("close");ink:close.foregroundColor
                        }
                        visible:pane.selectedFamily==="close"
                        anchors.centerIn:parent
                        width:pane.dimensions.close ?? implicitWidth
                        height:pane.buttonHeight("close",width,width*16/17)
                        radius:pane.buttonRadius("close",width,height,0)
                        interactive:pane.buttonValue("close","interactive")&&available
                        scale:pane.buttonScale("close",close.pressed,close.hovered)
                        Behavior on scale { NumberAnimation { duration:pane.buttonValue("close","motionDuration") } }
                        transform:Translate {
                            x:close.pressed?pane.buttonValue("close","pressOffsetX"):0
                            y:close.pressed?pane.buttonValue("close","pressOffsetY"):0
                            Behavior on x { NumberAnimation { duration:pane.buttonValue("close","motionDuration") } }
                            Behavior on y { NumberAnimation { duration:pane.buttonValue("close","motionDuration") } }
                        }
                        available:pane.buttonValue("close","available")
                        leftHoldEnabled:pane.buttonValue("close","leftHoldEnabled")
                        leftDoubleClickEnabled:pane.buttonValue("close","leftDoubleClickEnabled")
                        // Match ordinary WidgetChrome managed header exactly.
                        useStandardActionFace:true
                        washSafePerimeter:true
                        onCloseRequested:if(pane.buttonReference("close"))pane.closeRequests++
                    }
                    ResizeCubeButton {
                        id: cube
                        authoredStateColors:pane.buttonPaint("size")
                        objectName:"creationStationUniversalSizeSpecimen"
                        referenceArtworkVisible:!pane.iconFor("size")
                        contentGlowEnabled:!!pane.iconFor("size")
                        contentGlowSource:pane.iconFor("size")?assignedSize:null
                        CreationStationAssignedIcon {
                            id:assignedSize
                            objectName:"creationStationUniversalAssignedIcon_size"
                            anchors.centerIn:parent
                            width:Math.max(1,Math.min(parent.width,parent.height)*.72);height:width
                            record:pane.iconFor("size");ink:cube.foregroundColor
                        }
                        visible:pane.selectedFamily==="size"
                        anchors.centerIn:parent
                        width:pane.dimensions.size ?? implicitWidth
                        height:pane.buttonHeight("size",width,width*16/17)
                        radius:pane.buttonRadius("size",width,height,0)
                        interactive:pane.buttonValue("size","interactive")&&available
                        scale:pane.buttonScale("size",cube.pressed,cube.hovered)
                        Behavior on scale { NumberAnimation { duration:pane.buttonValue("size","motionDuration") } }
                        transform:Translate {
                            x:cube.pressed?pane.buttonValue("size","pressOffsetX"):0
                            y:cube.pressed?pane.buttonValue("size","pressOffsetY"):0
                            Behavior on x { NumberAnimation { duration:pane.buttonValue("size","motionDuration") } }
                            Behavior on y { NumberAnimation { duration:pane.buttonValue("size","motionDuration") } }
                        }
                        available:pane.buttonValue("size","available")
                        leftHoldEnabled:pane.buttonValue("size","leftHoldEnabled")
                        leftDoubleClickEnabled:pane.buttonValue("size","leftDoubleClickEnabled")
                        managementEnabled:true
                        onResizeStepRequested:delta=>{if(pane.buttonReference("size"))pane.resizeLevel=Math.max(0,Math.min(2,pane.resizeLevel+delta))}
                        onMenuRequested:if(pane.buttonReference("size"))pane.resizeMenu=!pane.resizeMenu
                    }
                    SoulButton {
                        id: soul
                        authoredStateColors:pane.buttonPaint("help")
                        objectName:"creationStationUniversalHelpSpecimen"
                        referenceArtworkVisible:!pane.iconFor("help")
                        contentGlowEnabled:!!pane.iconFor("help")
                        contentGlowSource:pane.iconFor("help")?assignedHelp:null
                        CreationStationAssignedIcon {
                            id:assignedHelp
                            objectName:"creationStationUniversalAssignedIcon_help"
                            anchors.centerIn:parent
                            width:Math.max(1,Math.min(parent.width,parent.height)*.72);height:width
                            record:pane.iconFor("help");ink:soul.foregroundColor
                        }
                        visible:pane.selectedFamily==="help"
                        anchors.centerIn:parent
                        width:pane.dimensions.help ?? 32
                        height:pane.buttonHeight("help",width,width)
                        radius:pane.buttonRadius("help",width,height,0)
                        interactive:pane.buttonValue("help","interactive")&&available
                        scale:pane.buttonScale("help",soul.pressed,soul.hovered)
                        Behavior on scale { NumberAnimation { duration:pane.buttonValue("help","motionDuration") } }
                        transform:Translate {
                            x:soul.pressed?pane.buttonValue("help","pressOffsetX"):0
                            y:soul.pressed?pane.buttonValue("help","pressOffsetY"):0
                            Behavior on x { NumberAnimation { duration:pane.buttonValue("help","motionDuration") } }
                            Behavior on y { NumberAnimation { duration:pane.buttonValue("help","motionDuration") } }
                        }
                        available:pane.buttonValue("help","available")
                        leftHoldEnabled:pane.buttonValue("help","leftHoldEnabled")
                        leftDoubleClickEnabled:pane.buttonValue("help","leftDoubleClickEnabled")
                        informationEnabled:pane.buttonReference("help")
                        contextId:"creation-station-universal-specimen"
                    }
                    ModeButton {
                        id: mode
                        authoredStateColors:pane.buttonPaint("mode")
                        objectName:"creationStationUniversalModeSpecimen"
                        anchors.centerIn:parent
                        customArtwork:!!pane.iconFor("mode")
                        customPrimaryGlowSource:assignedMode
                        CreationStationAssignedIcon {
                            id:assignedMode
                            objectName:"creationStationUniversalAssignedIcon_mode"
                            anchors.centerIn:parent
                            width:Math.max(1,Math.min(parent.width,parent.height)*.72);height:width
                            record:pane.iconFor("mode");ink:mode.primaryColor
                        }
                        visible:pane.selectedFamily==="mode"
                        width:pane.dimensions.mode ?? 78
                        height:pane.buttonHeight("mode",width,28)
                        radius:pane.buttonRadius("mode",width,height,0)
                        interactive:pane.buttonValue("mode","interactive")
                        scale:pane.buttonScale("mode",mode.pressed,mode.hovered)
                        Behavior on scale { NumberAnimation { duration:pane.buttonValue("mode","motionDuration") } }
                        transform:Translate {
                            x:mode.pressed?pane.buttonValue("mode","pressOffsetX"):0
                            y:mode.pressed?pane.buttonValue("mode","pressOffsetY"):0
                            Behavior on x { NumberAnimation { duration:pane.buttonValue("mode","motionDuration") } }
                            Behavior on y { NumberAnimation { duration:pane.buttonValue("mode","motionDuration") } }
                        }
                        textOnly:true;labelText:"MODE";labelFontSize:10
                        selected:pane.modeSelected
                        onTriggered:if(pane.buttonReference("mode"))pane.modeSelected=!pane.modeSelected
                    }
                    // Exact Trash dock visual source (modules/Trash.qml):
                    // real shared DockButton, monochrome recycle mark, green
                    // chassis and Omnitrix icon glow. Never instantiate its
                    // destructive owner or invoke any actual trash operation.
                    DockButton {
                        id:trash
                        objectName:"creationStationUniversalTrashSpecimen"
                        CreationStationAssignedIcon {
                            id:assignedTrash
                            objectName:"creationStationUniversalAssignedIcon_trash"
                            anchors.centerIn:parent
                            width:Math.max(1,Math.min(parent.width,parent.height)*.72);height:width
                            record:pane.iconFor("trash");ink:trash.foregroundColor
                        }
                        visible:pane.selectedFamily==="trash"
                        anchors.centerIn:parent
                        width:pane.dimensions.trash??50
                        height:pane.buttonHeight("trash",width,width)
                        radius:pane.buttonRadius("trash",width,height,width/100)
                        interactive:pane.buttonValue("trash","interactive")
                        scale:pane.buttonScale("trash",trash.pressed,trash.hovered)
                        Behavior on scale { NumberAnimation { duration:pane.buttonValue("trash","motionDuration") } }
                        transform:Translate {
                            x:trash.pressed?pane.buttonValue("trash","pressOffsetX"):0
                            y:trash.pressed?pane.buttonValue("trash","pressOffsetY"):0
                            Behavior on x { NumberAnimation { duration:pane.buttonValue("trash","motionDuration") } }
                            Behavior on y { NumberAnimation { duration:pane.buttonValue("trash","motionDuration") } }
                        }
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
                        contentGlowSource:pane.iconFor("trash")?assignedTrash:trashGlyph
                        Accessible.name:"Trash visual specimen; local toggle only"
                        Text {
                            id:trashGlyph
                            objectName:"creationStationUniversalTrashGlyph"
                            visible:!pane.iconFor("trash")
                            anchors.centerIn:parent
                            text:"♻︎";textFormat:Text.PlainText
                            font.pixelSize:Math.max(1,Math.round(trash.width*35/50))
                            color:trash.foregroundColor
                        }
                        onLeftClicked:if(pane.buttonReference("trash")){pane.trashOpen=!pane.trashOpen;pane.trashRequests++}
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
                            customStarContour:true
                            handleCornerRadius:pane.scrollbarValue("handleCornerRadius")
                            handleChamfer:pane.scrollbarValue("handleChamfer")
                            handlePolygonSides:pane.scrollbarValue("handlePolygonSides")
                            handleStarPoints:pane.scrollbarValue("handleStarPoints")
                            handleStarInner:pane.scrollbarValue("handleStarInner")
                            handleStarCurved:pane.scrollbarValue("handleStarCurved")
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
                width:pane.hasIconEditor?parent.availableWidth*.60:parent.availableWidth*.40;height:parent.height
                inset:8;fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35
                readonly property bool stateEditing:pane.selectedFamily!=="scrollbar"
                Column {
                    id:controlColumn
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    spacing:6
                    Row {
                        width:parent.width;height:24;spacing:4
                        GohuText {
                            width:controlFrame.stateEditing?Math.min(70,parent.width*.33):parent.width
                            height:parent.height;text:"UNIVERSAL";font.pixelSize:10;color:Colors.white
                            elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
                        }
                        ModeButton {
                            objectName:"creationStationUniversalImportIcon"
                            visible:controlFrame.stateEditing
                            width:Math.max(1,(parent.width-Math.min(70,parent.width*.33)-8)/2);height:24;textOnly:true;bordered:false;labelFontSize:9;labelText:"IMPORT"
                            enabled:!iconCatalog.picking
                            Accessible.name:"Choose local PNG for this button"
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onTriggered:pane.chooseImport()
                            Keys.onReturnPressed:pane.chooseImport();Keys.onSpacePressed:pane.chooseImport()
                        }
                        ModeButton {
                            objectName:"creationStationUniversalClearIcon"
                            visible:controlFrame.stateEditing
                            width:Math.max(1,(parent.width-Math.min(70,parent.width*.33)-8)/2);height:24;textOnly:true;bordered:false;labelFontSize:9;labelText:"RESTORE"
                            enabled:!!pane.iconFor(pane.selectedFamily)
                            Accessible.name:"Restore original button artwork"
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onTriggered:pane.clearIcon()
                            Keys.onReturnPressed:pane.clearIcon();Keys.onSpacePressed:pane.clearIcon()
                        }
                    }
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
                                    CreationStationSwatchButton {
                                        swatchInk:inkButton.ink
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
                                        onLeftClicked:{forceActiveFocus();pane.setStatePlaneColor(modelData)}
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
                                onTriggered:{forceActiveFocus();pane.adjust(modelData.delta)}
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
                        onTriggered:{forceActiveFocus();pane.resetDimension()}
                        onWheel:wheel=>workRail.handleWheel(wheel)
                    }
                    ModeButton {
                        objectName:"creationStationUniversalMechanicsToggle"
                        visible:controlFrame.stateEditing
                        width:parent.width;height:26;textOnly:true;bordered:false;labelFontSize:9
                        labelText:pane.buttonMechanicsExpanded?"MECHANICS −":"MECHANICS +"
                        selected:pane.buttonMechanicsExpanded
                        Accessible.name:"Expand actual button shape motion and input settings"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:pane.buttonMechanicsExpanded=!pane.buttonMechanicsExpanded
                        Keys.onReturnPressed:pane.buttonMechanicsExpanded=!pane.buttonMechanicsExpanded
                        Keys.onSpacePressed:pane.buttonMechanicsExpanded=!pane.buttonMechanicsExpanded
                    }
                    Loader {
                        width:parent.width
                        active:controlFrame.stateEditing&&pane.buttonMechanicsExpanded
                        visible:active;height:active?item?.implicitHeight??0:0
                        sourceComponent:CreationStationButtonMechanics {
                            family:pane.selectedFamily;settings:pane.buttonMechanics
                            specimen:pane.liveSpecimen;eventCounts:pane.selectedButtonEvents
                            onParameterRequested:(key,value)=>pane.setButtonParameter(key,value)
                            onResetRequested:pane.resetButtonMechanics()
                        }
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
                        visible:controlFrame.stateEditing;width:parent.width;height:visible?14:0
                        text:iconBrowser.importNotice+" // PNG"
                        color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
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
        id:workHorizontal
        objectName:"creationStationUniversalWorkspaceHorizontal"
        flickable:work;geometryMode:"viewport";orientation:Qt.Horizontal
        x:work.x;y:work.y+work.height+2;width:work.width
        handleStyle:"bar";horizontalWheelMode:"convert";visible:scrollable
        railColor:Colors.cyan;handleColor:Colors.magenta
    }
    NeonScrollBar {
        id:workRail
        objectName:"creationStationUniversalWorkspaceScrollbar"
        flickable:work;geometryMode:"viewport"
        x:work.x+work.width+2;y:work.y;height:work.height
        handleStyle:"bar";visible:scrollable
        railColor:Colors.cyan;handleColor:Colors.magenta
    }
}
