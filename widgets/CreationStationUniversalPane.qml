import QtQuick
import "../components"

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
        {id:"scrollbar",label:"SCROLLBAR",reference:"NeonScrollBar · bar handle 7 px"}
    ]
    property string selectedFamily: "close"
    property var dimensions: ({})
    property int closeRequests: 0
    property int resizeLevel: 1
    property bool resizeMenu: false
    property bool modeSelected: false
    readonly property int previewDimension: dimensions[selectedFamily] ?? referenceDimension
    readonly property int referenceDimension: selectedFamily==="close" ? 34
        : selectedFamily==="size" ? 34 : selectedFamily==="help" ? 32
        : selectedFamily==="mode" ? 78 : 7
    readonly property string referenceText: families.find(f=>f.id===selectedFamily)?.reference ?? ""
    function choose(id) {
        if(!families.some(f=>f.id===id))return;
        selectedFamily=id;
    }
    function adjust(delta) {
        const min=selectedFamily==="scrollbar"?3:selectedFamily==="mode"?48:24;
        const max=selectedFamily==="scrollbar"?14:selectedFamily==="mode"?144:64;
        const next=Math.min(max,Math.max(min,previewDimension+delta));
        dimensions=Object.assign({},dimensions,{[selectedFamily]:next});
    }
    function resetDimension() {
        let next=Object.assign({},dimensions);
        delete next[selectedFamily];
        dimensions=next;
    }
    Flickable {
        id: rail
        objectName:"creationStationUniversalFamilyRail"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:28
        contentWidth:Math.max(width,5*98+4*5)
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
                    width:(rail.contentWidth-20)/5;height:rail.height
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
        anchors.top:rail.bottom;anchors.topMargin:8
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        contentWidth:Math.max(width,470)
        contentHeight:Math.max(height,222)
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
                        objectName:"creationStationUniversalHelpSpecimen"
                        visible:pane.selectedFamily==="help"
                        anchors.centerIn:parent
                        width:pane.dimensions.help ?? 32
                        contextId:"creation-station-universal-specimen"
                    }
                    ModeButton {
                        id: mode
                        objectName:"creationStationUniversalModeSpecimen"
                        anchors.centerIn:parent
                        visible:pane.selectedFamily==="mode"
                        width:pane.dimensions.mode ?? 78;height:28
                        textOnly:true;labelText:"MODE";labelFontSize:10
                        selected:pane.modeSelected
                        onTriggered:pane.modeSelected=!pane.modeSelected
                    }
                    Item {
                        id: scrollPreview
                        objectName:"creationStationUniversalScrollSpecimen"
                        visible:pane.selectedFamily==="scrollbar"
                        anchors.fill:parent;anchors.margins:6
                        Flickable {
                            id: scrollContents
                            objectName:"creationStationUniversalScrollContents"
                            anchors.fill:parent;anchors.rightMargin:20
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
                            barHandleWidth:pane.dimensions.scrollbar ?? 7
                            barAreaWidth:Math.max(10,barHandleWidth+3)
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
                        :"LOCAL SCROLL // "+Math.round(scrollContents.contentY)
                    font.pixelSize:10;color:Colors.cyan
                    elide:Text.ElideRight
                }
            }
            SectionFrame {
                width:(parent.width-parent.spacing)*.40;height:parent.height
                inset:8;fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35
                Column {
                    anchors.fill:parent;spacing:6
                    GohuText {text:"UNIVERSAL // DRAFT";font.pixelSize:11;color:Colors.white}
                    GohuText {
                        text:pane.selectedFamily==="scrollbar"?"HANDLE WIDTH // "+pane.previewDimension+" px"
                            :"WIDTH // "+pane.previewDimension+" px"
                        font.pixelSize:10;color:Colors.yellow
                    }
                    Row {
                        width:parent.width;spacing:5;height:28
                        Repeater {
                            model:[{id:"minus",text:"−",delta:-1},{id:"plus",text:"+",delta:1}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationUniversalDimension_"+modelData.id
                                width:(parent.width-5)/2;height:28;textOnly:true;labelText:modelData.text
                                activeFocusOnTab:visible&&enabled
                                keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Accessible.name:modelData.delta>0?"Increase specimen width":"Decrease specimen width"
                                Keys.onReturnPressed:pane.adjust(modelData.delta)
                                Keys.onSpacePressed:pane.adjust(modelData.delta)
                                onTriggered:pane.adjust(modelData.delta)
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
                    }
                    GohuText {
                        width:parent.width;wrapMode:Text.WordWrap
                        text:"Actual shared controls. Local preview only. No global Apply or saved look coverage yet."
                        font.pixelSize:10;color:Colors.cyan
                    }
                }
            }
        }
    }
}
