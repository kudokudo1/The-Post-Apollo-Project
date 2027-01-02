import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

SectionFrame {
    id: pane
    objectName:"creationStationCanvasFormatPane"
    required property var draft
    required property var paletteDraft
    readonly property var selectedFormat: Format.normalize(draft.selectedShape?.format) || Format.defaults()
    readonly property var swatches: {
        const all=[{id:"default",label:"Default",hex:null}];
        if(paletteDraft) for(const id of paletteDraft.swatchNames)
            all.push({id:id,label:paletteDraft.labelFor(id),hex:String(paletteDraft.colorFor(id)).toUpperCase()});
        return all;
    }
    inset:6; fillColor:Colors.black;fillOpacity:.4
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    function updateFormat(changes) {
        const next=Format.edited(selectedFormat,changes);
        if(!next)return false;
        return draft.updateSelected({format:Format.isDefault(next)?null:next});
    }
    function selectDirect(kind,id) {
        if(kind==="vertical"){pageId="Vertical";verticalEditor.selectedId=id;}
        else if(kind==="subheader"){pageId="Subheaders";subheaderEditor.selectedId=id;}
        else pageId=kind==="horizontal"?"Detail":"Basic";
    }
    property string pageId:"Basic"
    readonly property bool detailPage:pageId==="Detail"
    Column {
        anchors.fill:parent
        spacing:3
        GohuText {
            text:"FORMAT // SELECTED SURFACE"
            color:Colors.white;font.pixelSize:10
        }
        Row {
            width:parent.width;height:24;spacing:3
            Repeater {
                model:["Basic","Detail","Subheaders","Vertical"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationFormatPage_"+modelData
                    width:(parent.width-3*parent.spacing)/4;height:24
                    textOnly:true;bordered:false;labelFontSize:10;labelText:modelData
                    selected:pane.pageId===modelData
                    onTriggered:pane.pageId=modelData
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:pane.pageId=modelData
                }
            }
        }
        Row {
            id: shapeRail
            width:parent.width;height:24;spacing:3
            Repeater {
                model:pane.draft.shapes.length
                ModeButton {
                    required property int index
                    readonly property string shapeId:pane.draft.shapes[index]?.id||"base"
                    objectName:"creationStationFormatShape_"+shapeId
                    width:(shapeRail.width-shapeRail.spacing*(pane.draft.shapes.length-1))/pane.draft.shapes.length
                    height:shapeRail.height;textOnly:true;bordered:false;labelFontSize:10
                    labelText:index===0?"Base":shapeId.slice(6)
                    selected:pane.draft.selectedShapeId===shapeId
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:"Format "+shapeId
                    onTriggered:pane.draft.selectShape(shapeId)
                    Keys.onReturnPressed:pane.draft.selectShape(shapeId)
                    Keys.onSpacePressed:pane.draft.selectShape(shapeId)
                }
            }
        }
        Column {
            visible:pane.pageId==="Basic"
            width:parent.width;spacing:3
        Item {
            width:parent.width;height:25
            GohuText {
                width:70;height:parent.height
                text:"Border";color:Colors.white;font.pixelSize:10
                verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationFormatBorderWidth"
                x:70;width:Math.max(1,parent.width-106);height:parent.height
                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                minimumValue:0;maximumValue:12;valueStep:1
                currentValue:pane.selectedFormat.borderWidth
                showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                accentColor:Colors.cyan
                Accessible.name:"Border thickness in logical pixels"
                onValueRequested:value=>pane.updateFormat({borderWidth:value})
            }
            GohuText {
                anchors.right:parent.right;width:32;height:parent.height
                text:pane.selectedFormat.borderWidth+"px"
                color:Colors.cyan;font.pixelSize:10
                verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
            }
        }
        Row {
            width:parent.width;height:23;spacing:3
            GohuText {
                width:46;height:parent.height
                text:"Color";color:Colors.white;font.pixelSize:10
                verticalAlignment:Text.AlignVCenter
            }
            Flickable {
                id: colorRail
                objectName:"creationStationFormatColorRail"
                width:parent.width-49;height:parent.height
                contentWidth:Math.max(width,swatchRow.implicitWidth);contentHeight:height
                clip:true;interactive:contentWidth>width
                boundsBehavior:Flickable.StopAtBounds
                flickableDirection:Flickable.HorizontalFlick
                Row {
                    id:swatchRow
                    height:colorRail.height;spacing:2
                    Repeater {
                        model:pane.swatches
                        CreationStationSwatchButton {
                            swatchInk:modelData.hex??Colors.white;swatchStyled:modelData.id!=="default"
                            required property var modelData
                            objectName:"creationStationFormatBorderColor_"+modelData.id
                            width:modelData.id==="default"?44:20;height:swatchRow.height
                            label:modelData.id==="default"?"Default":"";labelPixelSize:9;contentPadding:2
                            accentColor:modelData.hex??Colors.white;idleForegroundColor:accentColor
                            idleFillColor:modelData.id==="default"?Colors.black:swatchArt.faceFill
                            contentGlowSource:modelData.id==="default"?labelItem:swatchArt.glyphItem
                            trackCustomGlowLocally:modelData.id!=="default"
                            CreationStationColorSwatch {
                                id:swatchArt
                                objectName:"creationStationFormatBorderColorArt_"+modelData.id
                                anchors.fill:parent;anchors.margins:1
                                visible:modelData.id!=="default"
                                ink:modelData.hex??Colors.white
                            }
                            selected:modelData.id==="default"?pane.selectedFormat.borderColor===null
                                :pane.selectedFormat.borderSwatchId===modelData.id && pane.selectedFormat.borderColor===modelData.hex
                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                            activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                            Accessible.name:modelData.label+" border color"
                            onActiveFocusChanged:if(activeFocus) {
                                if(x<colorRail.contentX)colorRail.contentX=x;
                                else if(x+width>colorRail.contentX+colorRail.width)colorRail.contentX=x+width-colorRail.width;
                            }
                            function choose(){pane.updateFormat({borderSwatchId:modelData.hex?modelData.id:null,borderColor:modelData.hex})}
                            onLeftClicked:choose()
                            Keys.onReturnPressed:choose()
                            Keys.onSpacePressed:choose()
                            onWheel:wheel=>scrollRail.handleWheel(wheel)
                        }
                    }
                }
                NeonScrollBar {
                    id:scrollRail;flickable:colorRail;orientation:Qt.Horizontal
                    horizontalWheelMode:"convert";geometryMode:"viewport";visible:false
                }
            }
        }
        GohuText {
            width:parent.width;text:pane.selectedFormat.borderColor===null?"COLOR // FRAME DEFAULT":"COLOR // "+pane.selectedFormat.borderColor+" (snapshot)"
            color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
        }
        Row {
            id:headerRail
            width:parent.width;height:24;spacing:3
            GohuText {
                width:46;height:parent.height;text:"Header"
                color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
            }
            Repeater {
                model:[{id:"off",label:"Off"},{id:"top",label:"Top"},{id:"bottom",label:"Bottom"}]
                ModeButton {
                    required property var modelData
                    objectName:"creationStationFormatHeader_"+modelData.id
                    width:(headerRail.width-46-3*headerRail.spacing)/3;height:headerRail.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:modelData.label
                    selected:pane.selectedFormat.headerPlacement===modelData.id
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:modelData.label+" shared heading"
                    onTriggered:pane.updateFormat({headerPlacement:modelData.id})
                    Keys.onReturnPressed:pane.updateFormat({headerPlacement:modelData.id})
                    Keys.onSpacePressed:pane.updateFormat({headerPlacement:modelData.id})
                }
            }
        }
        Row {
            width:parent.width;height:24;spacing:3
            ModeButton {
                objectName:"creationStationFormatDividerToggle"
                width:(parent.width-parent.spacing)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10;labelText:"Divider"
                selected:pane.selectedFormat.dividerVisible
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:pane.updateFormat({dividerVisible:!selected})
                Keys.onReturnPressed:pane.updateFormat({dividerVisible:!selected})
                Keys.onSpacePressed:pane.updateFormat({dividerVisible:!selected})
            }
            ModeButton {resetArtwork:true;
                objectName:"creationStationFormatReset"
                width:(parent.width-parent.spacing)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10;labelText:"Reset Format"
                enabled:!!pane.draft.selectedShape.format
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:pane.draft.updateSelected({format:null})
                Keys.onReturnPressed:pane.draft.updateSelected({format:null})
                Keys.onSpacePressed:pane.draft.updateSelected({format:null})
            }
        }
        }
        Flickable {
            id: details
            objectName:"creationStationFormatDetailScroll"
            function reveal(control) {
                const pos=control.mapToItem(detailColumn,0,0).y;
                if(pos<contentY)contentY=pos;
                else if(pos+control.height>contentY+height)contentY=pos+control.height-height;
            }
            visible:pane.detailPage
            width:parent.width
            height:Math.max(0,pane.contentItem.height-y)
            contentHeight:detailColumn.implicitHeight
            clip:true;boundsBehavior:Flickable.StopAtBounds
            flickableDirection:Flickable.VerticalFlick
            Column {
                id:detailColumn
                width:details.width-12
                spacing:3
                Repeater {
                    model:[{key:"headerSize",label:"Text size",min:8,max:36,unit:"px"},
                        {key:"headerInset",label:"Inset",min:0,max:36,unit:"px"},
                        {key:"headerGap",label:"Header gap",min:0,max:36,unit:"px"},
                        {key:"dividerThickness",label:"Line width",min:1,max:8,unit:"px"},
                        {key:"dividerLength",label:"Line length",min:10,max:100,unit:"%"},
                        {key:"repeatCount",label:"Repeats",min:2,max:24,unit:""},
                        {key:"markSize",label:"Mark / gap",min:15,max:90,unit:"%"}]
                    Item {
                        id:parameter
                        required property var modelData
                        width:detailColumn.width;height:25
                        visible:!["repeatCount","markSize"].includes(modelData.key)
                            || !["solid","double"].includes(pane.selectedFormat.dividerPattern)
                        GohuText {
                            width:78;height:parent.height;text:parameter.modelData.label
                            color:Colors.white; font.pixelSize:10;verticalAlignment:Text.AlignVCenter
                        }
                        SelectorSlider {
                            objectName:"creationStationFormat_"+parameter.modelData.key
                            x:78;width:Math.max(1,parent.width-117);height:parent.height
                            selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                            minimumValue:parameter.modelData.min;maximumValue:parameter.modelData.max;valueStep:1
                            currentValue:pane.selectedFormat[parameter.modelData.key]
                            showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                            accentColor:Colors.cyan;Accessible.name:parameter.modelData.label
                            onActiveFocusChanged:if(activeFocus)details.reveal(this)
                            onValueRequested:value=>{const change={};change[parameter.modelData.key]=value;pane.updateFormat(change)}
                        }
                        GohuText {
                            anchors.right:parent.right;width:36;height:parent.height
                            text:pane.selectedFormat[parameter.modelData.key]+parameter.modelData.unit
                            color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
                        }
                    }
                }
                GohuText {text:"DIVIDER PATTERN";color:Colors.white;font.pixelSize:10}
                Flow {
                    width:parent.width;spacing:3
                    Repeater {
                        model:["solid","dash","dot","wave","star","double","zigzag"]
                        ModeButton {
                            required property string modelData
                            objectName:"creationStationFormatPattern_"+modelData
                            width:(detailColumn.width-9)/4;height:24
                            textOnly:true;bordered:false;labelFontSize:9;labelText:modelData
                            selected:pane.selectedFormat.dividerPattern===modelData
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus)details.reveal(this)
                            onWheel:wheel=>detailScrollRail.handleWheel(wheel)
                            onTriggered:pane.updateFormat({dividerPattern:modelData,dividerVisible:true})
                            Keys.onReturnPressed:pane.updateFormat({dividerPattern:modelData,dividerVisible:true})
                        }
                    }
                }
                GohuText {text:"ENDPOINTS";color:Colors.white;font.pixelSize:10}
                Row {
                    width:parent.width;spacing:3
                    Repeater {
                        model:["none","diamond","star","cap"]
                        ModeButton {
                            required property string modelData
                            objectName:"creationStationFormatEndpoint_"+modelData
                            width:(detailColumn.width-9)/4;height:24
                            textOnly:true;bordered:false;labelFontSize:9;labelText:modelData
                            selected:pane.selectedFormat.endpoint===modelData
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus)details.reveal(this)
                            onWheel:wheel=>detailScrollRail.handleWheel(wheel)
                            onTriggered:pane.updateFormat({endpoint:modelData,dividerVisible:true})
                            Keys.onReturnPressed:pane.updateFormat({endpoint:modelData,dividerVisible:true})
                        }
                    }
                }
                ModeButton {
                    objectName:"creationStationFormatDividerGlow"
                    width:parent.width;height:24;textOnly:true;bordered:false;labelFontSize:10;labelText:"Prism glow"
                    selected:pane.selectedFormat.dividerGlow
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onActiveFocusChanged:if(activeFocus)details.reveal(this)
                    onWheel:wheel=>detailScrollRail.handleWheel(wheel)
                    onTriggered:pane.updateFormat({dividerGlow:!selected,dividerVisible:true})
                    Keys.onReturnPressed:pane.updateFormat({dividerGlow:!selected,dividerVisible:true})
                }
            }
            NeonScrollBar {id:detailScrollRail;flickable:details;orientation:Qt.Vertical;geometryMode:"viewport"}
        }
        CreationStationCanvasVerticalDividerPane {
            id:verticalEditor
            visible:pane.pageId==="Vertical"
            width:parent.width;height:Math.max(0,pane.contentItem.height-y)
            formatPane:pane
        }
        CreationStationCanvasSubheaderPane {
            id:subheaderEditor
            visible:pane.pageId==="Subheaders"
            width:parent.width;height:Math.max(0,pane.contentItem.height-y)
            formatPane:pane
        }
    }
}
