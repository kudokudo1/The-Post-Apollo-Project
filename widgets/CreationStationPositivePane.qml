import QtQuick
import "../components"
import "../components/SurfaceContourGeometry.js" as Contour

SectionFrame {
    id:pane
    objectName:"creationStationPositiveTools"
    required property var draft
    property var paletteDraft:null
    property var textureDraft:null
    property string localColorRole:""
    readonly property var paletteRoles:paletteDraft?.swatchNames??[]
    readonly property string activeColorRole:paletteRoles.includes(localColorRole)?localColorRole:(paletteDraft?.selectedRole??"")
    readonly property string currentColor:paletteDraft?.colorFor(activeColorRole)??""
    function chooseColor(role) {
        const hex=paletteDraft?.colorFor(role);
        if(!draft.validLayerColor(hex))return false;
        localColorRole=role;
        return !draft.selectedPositiveLayer||draft.setPositiveParameter("color",hex);
    }
    inset:6;fillColor:Colors.black;fillOpacity:.4
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    Flickable {
        id:positiveScroll
        objectName:"creationStationPositiveToolsScroll"
        anchors.fill:parent;anchors.rightMargin:positiveRail.reservedExtent+3
        contentWidth:width;contentHeight:controls.implicitHeight
        boundsBehavior:Flickable.StopAtBounds;clip:true
        interactive:contentHeight>height
        Column {
        id:controls
        width:positiveScroll.width;spacing:4
        GohuText {
            text:"POSITIVE // FILLED LAYERS"
            color:Colors.white;font.pixelSize:10
        }
        Row {
            id:shapeRail
            width:parent.width;height:23;spacing:3
            Repeater {
                model:pane.draft.shapes.length
                ModeButton {
                    required property int index
                    readonly property string shapeId:pane.draft.shapes[index]?.id||"base"
                    objectName:"creationStationPositiveShape_"+shapeId
                    width:(shapeRail.width-shapeRail.spacing*(pane.draft.shapes.length-1))/pane.draft.shapes.length
                    height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                    labelText:index===0?"Base":shapeId.slice(6)
                    selected:pane.draft.selectedShapeId===shapeId
                    Accessible.name:"Select chassis "+shapeId
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:pane.draft.selectShape(shapeId)
                    Keys.onSpacePressed:pane.draft.selectShape(shapeId)
                    onTriggered:pane.draft.selectShape(shapeId)
                }
            }
        }
        Row {
            id:layerRail
            width:parent.width;height:24;spacing:3
            ModeButton {
                objectName:"creationStationPositiveRemoveLayer"
                width:24;height:parent.height;textOnly:true;bordered:false
                labelText:"−";labelFontSize:14
                enabled:!!pane.draft.selectedPositiveLayer;opacity:enabled?1:.35
                Accessible.name:"Remove selected filled layer"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.removePositiveLayer()
                Keys.onSpacePressed:pane.draft.removePositiveLayer()
                onTriggered:pane.draft.removePositiveLayer()
            }
            ModeButton {
                objectName:"creationStationPositiveLayer_base"
                width:(layerRail.width-88-layerRail.spacing*(pane.draft.positiveLayers.length+2))/(pane.draft.positiveLayers.length+1)
                height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                labelText:"Base";selected:pane.draft.selectedPositiveId==="base"
                Accessible.name:"Select nonremovable chassis base"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.selectPositiveLayer("base")
                Keys.onSpacePressed:pane.draft.selectPositiveLayer("base")
                onTriggered:pane.draft.selectPositiveLayer("base")
            }
            Repeater {
                model:pane.draft.positiveLayers.length
                ModeButton {
                    required property int index
                    readonly property var record:pane.draft.positiveLayers[index]||null
                    objectName:record?"creationStationPositiveLayer_"+record.id:""
                    width:(layerRail.width-88-layerRail.spacing*(pane.draft.positiveLayers.length+2))/(pane.draft.positiveLayers.length+1)
                    height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                    labelText:record?record.id.slice(9):""
                    selected:!!record&&pane.draft.selectedPositiveId===record.id
                    Accessible.name:record?"Select layer "+record.id:""
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:if(record) pane.draft.selectPositiveLayer(record.id)
                    Keys.onSpacePressed:if(record) pane.draft.selectPositiveLayer(record.id)
                    onTriggered:if(record) pane.draft.selectPositiveLayer(record.id)
                }
            }
            ModeButton {
                objectName:"creationStationPositiveAddLayer"
                width:64;height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                labelText:"Add Layer"
                enabled:pane.draft.positiveLayers.length<pane.draft.maxPositiveLayers&&pane.draft.validLayerColor(pane.currentColor)
                opacity:enabled?1:.35
                Accessible.name:"Add filled layer using selected local Palette color"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.addPositiveLayer(pane.currentColor)
                Keys.onSpacePressed:pane.draft.addPositiveLayer(pane.currentColor)
                onTriggered:pane.draft.addPositiveLayer(pane.currentColor)
            }
        }
        Row {
            width:parent.width;height:24;spacing:4
            visible:!!pane.draft.selectedPositiveLayer
            ModeButton {
                objectName:"creationStationPositiveLowerLayer"
                width:(parent.width-parent.spacing)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10;labelText:"Lower"
                enabled:pane.draft.selectedPositiveIndex>0;opacity:enabled?1:.35
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.movePositiveLayer(-1)
                Keys.onSpacePressed:pane.draft.movePositiveLayer(-1)
                onTriggered:pane.draft.movePositiveLayer(-1)
            }
            ModeButton {
                objectName:"creationStationPositiveRaiseLayer"
                width:(parent.width-parent.spacing)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10;labelText:"Raise"
                enabled:pane.draft.selectedPositiveIndex>=0&&pane.draft.selectedPositiveIndex<pane.draft.positiveLayers.length-1
                opacity:enabled?1:.35
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.movePositiveLayer(1)
                Keys.onSpacePressed:pane.draft.movePositiveLayer(1)
                onTriggered:pane.draft.movePositiveLayer(1)
            }
        }
        Row {
            width:parent.width;height:24;spacing:5
            visible:!!pane.draft.selectedPositiveLayer
            SurfaceFrame {
                objectName:"creationStationPositiveColor"
                width:24;height:24;borderColor:selectedColorArt.ink;borderWidth:1
                fillColor:selectedColorArt.faceFill
                CreationStationColorSwatch {
                    id:selectedColorArt
                    objectName:"creationStationPositiveSelectedColorArt"
                    anchors.fill:parent;anchors.margins:2
                    ink:pane.draft.selectedPositiveLayer?.color||"transparent"
                }
            }
            ModeButton {
                objectName:"creationStationPositivePaletteColor"
                width:parent.width-58;height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                labelText:"Use Selected Color"
                enabled:pane.draft.validLayerColor(pane.currentColor)
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:pane.draft.setPositiveParameter("color",pane.currentColor)
                Keys.onSpacePressed:pane.draft.setPositiveParameter("color",pane.currentColor)
                onTriggered:pane.draft.setPositiveParameter("color",pane.currentColor)
            }
            SurfaceFrame {
                width:24;height:24;borderColor:paletteColorArt.ink;borderWidth:1
                fillColor:paletteColorArt.faceFill
                CreationStationColorSwatch {
                    id:paletteColorArt
                    objectName:"creationStationPositivePaletteColorArt"
                    anchors.fill:parent;anchors.margins:2
                    ink:pane.currentColor||"transparent"
                }
            }
        }
        GohuText {
            width:parent.width;height:13;elide:Text.ElideRight
            text:pane.draft.selectedPositiveLayer?"LAYER COLOR // CLICK A SWATCH":"NEXT LAYER COLOR // CLICK A SWATCH"
            color:Colors.white;font.pixelSize:10
        }
        Item {
            id:paletteHost
            objectName:"creationStationPositivePaletteHost"
            width:parent.width
            height:paletteScroll.height+paletteBar.reservedExtent+2
            Flickable {
                id:paletteScroll
                objectName:"creationStationPositivePaletteScroll"
                anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
                // The viewport includes the entire swatch and caption;
                // the box-mode scrollbar owns an independent gutter below.
                height:Math.max(30,19+Math.ceil(captionMeasure.implicitHeight))
                contentWidth:Math.max(width,pane.paletteRoles.length*38+3*Math.max(0,pane.paletteRoles.length-1))
                contentHeight:height;clip:true;interactive:contentWidth>width
                boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick
                Row {
                    width:paletteScroll.contentWidth;height:paletteScroll.height;spacing:3
                    Repeater {
                        model:pane.paletteRoles
                        Item {
                            required property string modelData
                            width:38;height:paletteScroll.height
                            CreationStationSwatchButton {
                                swatchInk:pane.paletteDraft.colorFor(modelData)
                                id:swatch
                                objectName:"creationStationPositiveSwatch_"+modelData
                                width:parent.width;height:19
                                label:"";showLabel:false;accentColor:Colors.white
                                idleFillColor:art.faceFill
                                selected:pane.activeColorRole===modelData
                                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                contentGlowEnabled:false
                                Accessible.name:pane.paletteDraft.labelFor(modelData)+" "+pane.paletteDraft.colorFor(modelData)
                                activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                                onActiveFocusChanged:if(activeFocus) {
                                    if(parent.x<paletteScroll.contentX)paletteScroll.contentX=parent.x;
                                    else if(parent.x+parent.width>paletteScroll.contentX+paletteScroll.width)
                                        paletteScroll.contentX=parent.x+parent.width-paletteScroll.width;
                                }
                                onLeftClicked:pane.chooseColor(modelData)
                                Keys.onReturnPressed:pane.chooseColor(modelData)
                                Keys.onSpacePressed:pane.chooseColor(modelData)
                                onWheel:wheel=>paletteBar.handleWheel(wheel)
                                CreationStationColorSwatch {
                                    id:art
                                    anchors.fill:parent;anchors.margins:1
                                    ink:pane.paletteDraft.colorFor(modelData)
                                }
                            }
                            GohuText {
                                objectName:"creationStationPositiveSwatchCaption_"+modelData
                                anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                                horizontalAlignment:Text.AlignHCenter
                                text:pane.paletteDraft.labelFor(modelData);font.pixelSize:8;elide:Text.ElideRight
                                color:swatch.selected?Colors.magenta:Colors.white
                            }
                        }
                    }
                }
            }
            GohuText {id:captionMeasure;visible:false;text:"Mg";font.pixelSize:8}
            NeonScrollBar {
                id:paletteBar
                objectName:"creationStationPositivePaletteScrollbar"
                flickable:paletteScroll;orientation:Qt.Horizontal;horizontalWheelMode:"convert"
                geometryMode:"box";geometryHost:paletteHost;placement:"bottom"
                barAreaWidth:6;barHandleWidth:5;railWidth:2
                handleStyle:"bar";railColor:Colors.cyan;handleColor:Colors.magenta
                visible:scrollable
            }
        }
        GohuText {
            width:parent.width;wrapMode:Text.WordWrap
            text:"Base chassis remains. Choose a swatch, then add an independent fill."
            color:Colors.white;font.pixelSize:10
            visible:!pane.draft.selectedPositiveLayer
        }
        ActionButton {
            objectName:"creationStationPositiveTextureToggle"
            width:parent.width;height:26;visible:!!pane.draft.selectedPositiveLayer
            label:"Texture"
            selected:pane.draft.selectedPositiveLayer?.textureEnabled===true
            accentColor:Colors.cyan
            acceptedButtons:Qt.LeftButton
            enabled:selected||!!pane.textureDraft?.recipe
            activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
            keyboardActivationSignal:"leftClicked"
            Accessible.name:"Selected Positive layer texture: "+(selected?"on; turn off":"off; turn on with current Magick recipe")
            Keys.onReturnPressed:if(enabled)pane.draft.togglePositiveTexture(pane.textureDraft?.recipe)
            Keys.onSpacePressed:if(enabled)pane.draft.togglePositiveTexture(pane.textureDraft?.recipe)
            onLeftClicked:pane.draft.togglePositiveTexture(pane.textureDraft?.recipe)
        }
        Grid {
            width:parent.width;columns:3;spacing:3
            height:visible?2*24+spacing:0;visible:!!pane.draft.selectedPositiveLayer
            Repeater {
                model:[{id:"inherit",label:"Inherit"},{id:"radius",label:"Radius"},{id:"chamfer",label:"Chamfer"},
                    {id:"ellipse",label:"Ellipse"},{id:"polygon",label:"Polygon"},{id:"star",label:"Star"}]
                ModeButton {
                    required property var modelData
                    objectName:"creationStationPositiveContour_"+modelData.id
                    width:(parent.width-parent.spacing*2)/3;height:24
                    textOnly:true;bordered:false;labelFontSize:10;labelText:modelData.label
                    selected:(pane.draft.selectedPositiveLayer?.contour??"inherit")===modelData.id
                    Accessible.name:modelData.label+" filled layer"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:pane.draft.setPositiveParameter("contour",modelData.id)
                    Keys.onSpacePressed:pane.draft.setPositiveParameter("contour",modelData.id)
                    onTriggered:pane.draft.setPositiveParameter("contour",modelData.id)
                }
            }
        }
        ModeButton {
            objectName:"creationStationPositiveStarCurved"
            width:parent.width;height:visible?24:0
            visible:pane.draft.selectedPositiveLayer?.contour==="star"
            textOnly:true;bordered:false;labelFontSize:10;labelText:"Curved"
            selected:pane.draft.selectedPositiveLayer?.starCurved??true
            Accessible.name:"Curved star edges"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            Keys.onReturnPressed:pane.draft.setPositiveParameter("starCurved",!selected)
            Keys.onSpacePressed:pane.draft.setPositiveParameter("starCurved",!selected)
            onTriggered:pane.draft.setPositiveParameter("starCurved",!selected)
        }
        Repeater {
            model:[{id:"centerX",label:"X",max:1000},{id:"centerY",label:"Y",max:1000},{id:"insetX",label:"Inset X",max:450},{id:"insetY",label:"Inset Y",max:450},{id:"opacity",label:"Opacity",max:1000},
                {id:"radius",label:"Radius",max:500,contour:"radius"},{id:"cut",label:"Cut",max:500,contour:"chamfer"},
                {id:"sides",label:"Sides",min:3,max:Contour.maxSides,contour:"polygon"},
                {id:"starPoints",label:"Points",min:3,max:Contour.maxStarPoints,contour:"star"},{id:"starInner",label:"Indent",min:100,max:950,contour:"star"}]
            Item {
                id:control
                required property var modelData
                readonly property int value:pane.draft.selectedPositiveLayer?.[modelData.id]??({centerX:500,centerY:500,radius:150,cut:150,sides:6,starPoints:4,starInner:453}[modelData.id]??0)
                visible:!!pane.draft.selectedPositiveLayer&&(!modelData.contour||pane.draft.selectedPositiveLayer.contour===modelData.contour)
                width:parent.width;height:visible?24:0
                GohuText {
                    width:54;height:parent.height;text:control.modelData.label
                    color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
                }
                SelectorSlider {
                    objectName:"creationStationPositiveSlider_"+control.modelData.id
                    x:58;width:Math.max(1,parent.width-104);height:parent.height
                    selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                    minimumValue:control.modelData.min??0;maximumValue:control.modelData.max
                    valueStep:1;currentValue:control.value;showIndexReadout:false
                    responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                    Accessible.name:control.modelData.label+(["sides","starPoints"].includes(control.modelData.id)?" count":" percent of layer")
                    onValueRequested:value=>pane.draft.setPositiveParameter(control.modelData.id,value)
                }
                GohuText {
                    anchors.right:parent.right;width:42;height:parent.height
                    text:["sides","starPoints"].includes(control.modelData.id)?String(control.value):(control.value/10).toFixed(1)+"%"
                    color:Colors.cyan;font.pixelSize:10
                    horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                }
            }
        }
        }
    }
    NeonScrollBar {
        id:positiveRail
        objectName:"creationStationPositiveToolsScrollbar"
        flickable:positiveScroll;geometryMode:"viewport"
        mountingParent:pane
        x:pane.leftInset+positiveScroll.x+positiveScroll.width+3
        y:pane.topInset+positiveScroll.y;height:positiveScroll.height
        preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true
        visible:scrollable
    }
}
