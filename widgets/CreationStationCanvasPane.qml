import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationCanvasPane"
    required property var draft
    required property var textureDraft
    required property string modeId
    property var look: null
    property var lookPalette: null
    Flickable {
        id: workspace
        anchors.fill:parent
        contentWidth:Math.max(width,570)
        contentHeight:Math.max(height,165)
        clip:interactive
        interactive:contentWidth>width||contentHeight>height
        boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.AutoFlickDirection
        Row {
            width:Math.min(workspace.contentWidth,900)
            height:workspace.contentHeight
            x:(workspace.contentWidth-width)/2
            spacing:12
            SectionFrame {
                id: previewPane
                objectName:"creationStationCanvasPreviewPane"
                width:(parent.width-parent.spacing)*.55
                height:parent.height
                inset:6
                fillColor:Colors.black;fillOpacity:.4
                borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                GohuText {
                    id: heading
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    text:pane.look?"PREVIEW // SHARED LOOK DRAFT":"PREVIEW // DRAFT"
                    font.pixelSize:10;color:Colors.white
                }
                Item {
                    id: previewArea
                    objectName:"creationStationCanvasPreviewArea"
                    anchors.top:heading.bottom;anchors.topMargin:5
                    anchors.bottom: readout.top;anchors.bottomMargin:5
                    anchors.left:parent.left;anchors.right:parent.right
                    // Only display scale is constrained by the preview box.
                    // Logical dimensions and native corner radius stay exact.
                    readonly property real previewScale:Math.max(0,Math.min(1,
                        (width-8)/pane.draft.logicalWidth,(height-8)/pane.draft.logicalHeight))
                    SurfaceFrame {
                        id: specimen
                        objectName:"creationStationCanvasSpecimen"
                        visible:!pane.look
                        anchors.centerIn:parent
                        width:pane.draft.logicalWidth*previewArea.previewScale
                        height:pane.draft.logicalHeight*previewArea.previewScale
                        radius:pane.draft.cornerRadius*previewArea.previewScale
                        chamferCut:pane.draft.chamferCut*previewArea.previewScale
                        fillColor:Colors.dark
                        borderColor:Colors.white
                        borderWidth:1
                        fillOpacity:1
                        Loader {
                            anchors.fill:parent
                            active:pane.draft.textureEnabled && pane.draft.appliedTexture!==null
                            sourceComponent:CreationStationTextureRenderer {
                                objectName:"creationStationCanvasAppliedTexture"
                                grainObjectName:"creationStationCanvasAppliedGrain"
                                recipe:pane.draft.appliedTexture
                                chamferCut:specimen.effectiveChamferCut
                                roundedRadius:specimen.chamfered?0:specimen.radius
                            }
                        }
                    }
                    Loader {
                        anchors.centerIn:parent
                        width:pane.draft.logicalWidth*previewArea.previewScale
                        height:pane.draft.logicalHeight*previewArea.previewScale
                        active:!!pane.look && !!pane.lookPalette
                        sourceComponent:CreationStationLookSpecimen {
                            look:pane.look.sections
                            palette:pane.lookPalette
                            radius:pane.draft.cornerRadius*previewArea.previewScale
                            cornerCut:pane.draft.chamferCut*previewArea.previewScale
                            textureRecipe:pane.draft.textureEnabled===false?null:pane.draft.appliedTexture
                        }
                    }
                }
                GohuText {
                    id: readout
                    objectName:"creationStationCanvasPreviewReadout"
                    anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                    horizontalAlignment:Text.AlignHCenter
                    font.pixelSize:10;color:Colors.cyan
                    text:pane.draft.logicalWidth+" × "+pane.draft.logicalHeight+(pane.draft.cornerMode==="chamfered"?" // CUT "+pane.draft.chamferCut:" // R "+pane.draft.cornerRadius)
                        +" // "+Math.round(previewArea.previewScale*100)+"%"
                }
            }
            Item {
                id: tools
                objectName:"creationStationCanvasToolArea"
                width:parent.width-previewPane.width-parent.spacing
                height:parent.height
                // Keep this region and the exact same preview when switching
                // to other Canvas submodes; their tools are still undesigned.
                Loader {
                    anchors.fill:parent
                    active:pane.modeId==="shape"
                    sourceComponent: SectionFrame {
                        objectName:"creationStationCanvasShapeTools"
                        inset:6;fillColor:Colors.black;fillOpacity:.4
                        borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                        ActionButton {
                            id: applyTextureButton
                            objectName:"creationStationCanvasApplyTexture"
                            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                            height:26
                            label:"Texture"
                            selected:pane.draft.textureEnabled
                            accentColor:Colors.cyan
                            acceptedButtons:Qt.LeftButton
                            enabled:pane.draft.textureEnabled || !!pane.textureDraft
                            activeFocusOnTab:visible&&enabled
                            keyboardSelected:activeFocus
                            keyboardActivationSignal:"leftClicked"
                            Accessible.name:"Texture preview: "+(selected?"on; turn off":"off; turn on with current Magick recipe")
                            Keys.onReturnPressed:if(enabled) pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                            Keys.onSpacePressed:if(enabled) pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                            onLeftClicked:pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                        }
                        Column {
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            anchors.bottom:applyTextureButton.top;anchors.bottomMargin:4
                            spacing:3
                            GohuText {
                                text:"SHAPE // OUTER CORNERS"
                                color:Colors.white;font.pixelSize:10
                            }
                            Row {
                                width:parent.width;height:24;spacing:5
                                Repeater {
                                    model:[{id:"rounded",label:"Radius"},{id:"chamfered",label:"Chamfered"}]
                                    ModeButton {
                                        required property var modelData
                                        objectName:"creationStationCanvasCorner_"+modelData.id
                                        width:(parent.width-parent.spacing)/2;height:parent.height
                                        textOnly:true;bordered:false;labelFontSize:10
                                        labelText:modelData.label
                                        selected:modelData.id==="rounded"?pane.draft.cornerMode!=="chamfered":pane.draft.cornerMode==="chamfered"
                                        activeFocusOnTab:visible&&enabled
                                        keyboardActive:activeFocus;keyboardSelected:activeFocus
                                        Accessible.name:modelData.label
                                        Keys.onReturnPressed:if(!selected) pane.draft.chooseCorners(modelData.id)
                                        Keys.onSpacePressed:if(!selected) pane.draft.chooseCorners(modelData.id)
                                        onTriggered:if(!selected) pane.draft.chooseCorners(modelData.id)
                                    }
                                }
                            }
                            Repeater {
                                model:[{id:"width",label:"Width"},{id:"height",label:"Height"},{id:"corner",label:"Radius"}]
                                Item {
                                    id: row
                                    required property var modelData
                                    readonly property string controlId:modelData.id==="corner"?(pane.draft.cornerMode==="chamfered"?"cut":"radius"):modelData.id
                                    readonly property string controlLabel:controlId==="cut"?"Cut":modelData.label
                                    readonly property int value:controlId==="width"?pane.draft.logicalWidth:controlId==="height"?pane.draft.logicalHeight:controlId==="cut"?pane.draft.chamferCut:pane.draft.cornerRadius
                                    readonly property int minimum:controlId==="width"?pane.draft.minWidth:controlId==="height"?pane.draft.minHeight:controlId==="cut"?1:0
                                    readonly property int maximum:modelData.id==="width"?pane.draft.maxWidth:modelData.id==="height"?pane.draft.maxHeight:pane.draft.maxRadius
                                    width:parent.width;height:25
                                    GohuText {
                                        width:45;height:parent.height
                                        text:row.controlLabel
                                        verticalAlignment:Text.AlignVCenter
                                        color:Colors.white;font.pixelSize:10
                                    }
                                    SelectorSlider {
                                        objectName:"creationStationCanvasSlider_"+row.controlId
                                        x:49;width:Math.max(1,parent.width-49-34);height:parent.height
                                        selectorProfile:"step";horizontalLayout:true
                                        horizontalTrackInset:1
                                        minimumValue:row.minimum;maximumValue:row.maximum
                                        valueStep:1;currentValue:row.value
                                        showIndexReadout:false
                                        responsiveHardware:true;responsiveThumbMinLength:9
                                        accentColor:Colors.cyan
                                        Accessible.name:row.controlLabel+" draft pixels"
                                        onValueRequested:value=>{
                                            if(row.controlId==="radius") pane.draft.setRadius(value);
                                            else if(row.controlId==="cut") pane.draft.setChamfer(value);
                                            else pane.draft.setDimension(row.controlId,value);
                                        }
                                    }
                                    GohuText {
                                        anchors.right:parent.right;width:30;height:parent.height
                                        text:row.value
                                        color:Colors.cyan;font.pixelSize:10
                                        horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
