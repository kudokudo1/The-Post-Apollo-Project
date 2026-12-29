import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationTextureBuild"
    required property var draft
    required property var canvasDraft
    property string previewTarget:""
    readonly property bool formAvailable:!!canvasDraft && !canvasDraft.shapes.some(shape=>
        (Array.isArray(shape.positiveLayers)&&shape.positiveLayers.length>0)
        ||(Array.isArray(shape.negativeHoles)&&shape.negativeHoles.length>0))
    function togglePreview(target) {
        if (!canvasDraft || (target!=="shape"&&target!=="form") || (target==="form"&&!formAvailable)) return false;
        draft.reliefEnabled=false;
        previewTarget=previewTarget===target?"":target;
        return true;
    }
    onFormAvailableChanged:if(!formAvailable&&previewTarget==="form") previewTarget=""
    Flickable {
        id: workspace
        anchors.fill: parent
        contentWidth: Math.max(width, 500)
        contentHeight: Math.max(height, pane.draft.reliefEnabled ? 370 : pane.draft.detailsOpen && pane.draft.pattern!=="grain" ? 455 : 270)
        clip: interactive
        interactive: contentWidth>width || contentHeight>height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.AutoFlickDirection
        Row {
            width: Math.min(workspace.contentWidth-20,900)
            height: workspace.contentHeight
            x:(workspace.contentWidth-width)/2
            spacing: 8
            SectionFrame {
                width: (parent.width-parent.spacing)*.5
                height: Math.max(245,workspace.height)
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                GohuText {
                    id: previewHeading
                    anchors.top: parent.top
                    text: "STARTING RECIPE // REPLACES DRAFT"
                    color: Colors.white; font.pixelSize: 10
                }
                Grid {
                    id: presetGrid
                    anchors.top: previewHeading.bottom; anchors.topMargin: 5
                    anchors.left: parent.left; anchors.right: parent.right
                    columns:3; spacing:3
                    Repeater {
                        model:pane.draft.presets
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationTexturePreset_"+modelData.id
                            width:(presetGrid.width-2*presetGrid.spacing)/3;height:24
                            textOnly:true;bordered:false;labelFontSize:10
                            labelText:modelData.label
                            selected:pane.draft.selectedPresetId===modelData.id
                            Accessible.name:"Load "+labelText+" static starting recipe, replaces draft"
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Keys.onReturnPressed:pane.draft.loadPreset(modelData.id)
                            Keys.onSpacePressed:pane.draft.loadPreset(modelData.id)
                            onTriggered:pane.draft.loadPreset(modelData.id)
                        }
                    }
                }
                Row {
                    id: previewModeRow
                    anchors.top:presetGrid.bottom;anchors.topMargin:4
                    anchors.left:parent.left;anchors.right:parent.right
                    height:24;spacing:4
                    Repeater {
                        model:[{id:"flat",label:"Flat Pattern"},{id:"relief",label:"3D Relief"}]
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationTexturePreview_"+modelData.id
                            width:(previewModeRow.width-previewModeRow.spacing)/2;height:parent.height
                            textOnly:true;bordered:false;labelFontSize:10
                            labelText:modelData.label
                            selected:pane.previewTarget===""&&(modelData.id==="relief")===pane.draft.reliefEnabled
                            Accessible.name:modelData.label+" specimen inspection"
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function choose() {
                                pane.previewTarget="";
                                pane.draft.reliefEnabled=modelData.id==="relief";
                            }
                            Keys.onReturnPressed:choose()
                            Keys.onSpacePressed:choose()
                            onTriggered:choose()
                        }
                    }
                }
                SurfaceFrame {
                    id: specimen
                    objectName: "creationStationTextureSpecimen"
                    anchors.top: previewModeRow.bottom; anchors.topMargin: 5
                    anchors.left: parent.left; anchors.right: previewActions.left;anchors.rightMargin:5
                    anchors.bottom: parent.bottom
                    fillColor: Colors.forestPlastic("original-crt").base
                    fillOpacity:pane.previewTarget===""?1:0
                    borderColor: Colors.forestPlastic("original-crt").edge
                    borderWidth: pane.previewTarget===""?1:0
                    Loader {
                        anchors.fill:parent;anchors.margins:2
                        active:pane.previewTarget===""&&!pane.draft.reliefEnabled
                        sourceComponent:CreationStationTextureRenderer {
                            objectName:"creationStationTextureRenderer"
                            recipe:pane.draft.recipe
                        }
                    }
                    Loader {
                        anchors.fill:parent;anchors.margins:2
                        active:pane.previewTarget===""&&pane.draft.reliefEnabled
                        sourceComponent:CreationStationMaterialRelief {
                            parameters:pane.draft.selectedLayer
                            settings:pane.draft.reliefSettings
                        }
                    }
                    Loader {
                        anchors.fill:parent
                        active:pane.previewTarget!=="" && !!pane.canvasDraft
                        sourceComponent:CreationStationTextureGeometryPreview {
                            canvas:pane.canvasDraft
                            recipe:pane.draft.recipe
                            target:pane.previewTarget
                            formAvailable:pane.formAvailable
                        }
                    }
                }
                Column {
                    id:previewActions
                    anchors.top:specimen.top;anchors.right:parent.right
                    width:96;spacing:4
                    Repeater {
                        model:[{id:"shape",label:"Apply Shape"},{id:"form",label:"Apply Form"}]
                        ActionButton {
                            required property var modelData
                            objectName:"creationStationTexturePreview_"+modelData.id
                            width:previewActions.width;height:26
                            label:modelData.label;labelPixelSize:9
                            accentColor:Colors.cyan
                            selected:pane.previewTarget===modelData.id
                            enabled:!!pane.canvasDraft&&(modelData.id!=="form"||pane.formAvailable)
                            acceptedButtons:Qt.LeftButton
                            activeFocusOnTab:visible&&enabled
                            keyboardSelected:activeFocus;keyboardActivationSignal:"leftClicked"
                            Accessible.name:modelData.label+" preview: "+(selected?"on; turn off":"off; turn on")
                            Keys.onReturnPressed:if(enabled)pane.togglePreview(modelData.id)
                            Keys.onSpacePressed:if(enabled)pane.togglePreview(modelData.id)
                            onLeftClicked:pane.togglePreview(modelData.id)
                        }
                    }
                    GohuText {
                        objectName:"creationStationTexturePreviewStatus"
                        width:parent.width;height:30;wrapMode:Text.Wrap
                        text:pane.previewTarget==="shape"?"SELECTED SHAPE ONLY"
                            :pane.previewTarget==="form"?"FORM // "+pane.canvasDraft.shapes.length+" SHAPES"
                            :pane.draft.reliefEnabled?"SELECTED LAYER RELIEF":!pane.formAvailable?"FORM COMPOSITION PENDING":"MATERIAL SWATCH"
                        color:Colors.cyan;font.pixelSize:8
                    }
                }
            }
            SectionFrame {
                width: (parent.width-parent.spacing)*.5
                height: parent.height
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                Column {
                    anchors.fill: parent
                    spacing: 3
                    Row {
                        width: parent.width; height: 20; spacing: 4
                        GohuText {
                            width: parent.width-70; height: parent.height
                            text: "PATTERN / LAYERS"
                            color: Colors.white; font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                        ModeButton {
                            objectName: "creationStationTextureReset"
                            width: 66; height: parent.height
                            textOnly: true; bordered: false; labelText: "Reset"; labelFontSize: 10
                            activeFocusOnTab: visible && enabled
                            keyboardActive: activeFocus; keyboardSelected: activeFocus
                            Keys.onReturnPressed: pane.draft.reset()
                            Keys.onSpacePressed: pane.draft.reset()
                            onTriggered: pane.draft.reset()
                        }
                    }
                    Row {
                        id: layerRail
                        width:parent.width;height:24;spacing:4
                        ModeButton {
                            objectName:"creationStationTextureRemoveLayer"
                            width:24;height:parent.height;textOnly:true;bordered:false
                            labelText:"−";labelFontSize:14
                            enabled:pane.draft.layers.length>1;opacity:enabled?1:.35
                            Accessible.name:"Remove selected material layer"
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Keys.onReturnPressed:pane.draft.removeLayer()
                            Keys.onSpacePressed:pane.draft.removeLayer()
                            onTriggered:pane.draft.removeLayer()
                        }
                        Repeater {
                            model:pane.draft.layers.length
                            ModeButton {
                                required property int index
                                readonly property string layerId:pane.draft.layers[index].id
                                objectName:"creationStationTextureLayer_"+layerId
                                width:(layerRail.width-48-layerRail.spacing*(pane.draft.layers.length+1))/pane.draft.layers.length
                                height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                                labelText:"Layer "+(index+1)
                                selected:pane.draft.selectedLayerId===layerId
                                Accessible.name:labelText
                                activeFocusOnTab:visible&&enabled
                                keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Keys.onReturnPressed:pane.draft.selectLayer(layerId)
                                Keys.onSpacePressed:pane.draft.selectLayer(layerId)
                                onTriggered:pane.draft.selectLayer(layerId)
                            }
                        }
                        ModeButton {
                            objectName:"creationStationTextureAddLayer"
                            width:24;height:parent.height;textOnly:true;bordered:false
                            labelText:"+";labelFontSize:14
                            enabled:pane.draft.layers.length<pane.draft.maxLayers;opacity:enabled?1:.35
                            Accessible.name:"Add material layer"
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Keys.onReturnPressed:pane.draft.addLayer()
                            Keys.onSpacePressed:pane.draft.addLayer()
                            onTriggered:pane.draft.addLayer()
                        }
                    }
                    Grid {
                        id: patternGrid
                        width:parent.width
                        columns:3;spacing:3
                        Repeater {
                            model:pane.draft.patterns
                            ModeButton {
                                required property string modelData
                                objectName:"creationStationTexturePatternMode_"+modelData
                                width:(patternGrid.width-2*patternGrid.spacing)/3;height:24
                                textOnly:true;bordered:false;labelFontSize:10
                                labelText:modelData.charAt(0).toUpperCase()+modelData.slice(1)
                                selected:pane.draft.pattern===modelData
                                Accessible.name:labelText+" pattern"
                                activeFocusOnTab:visible&&enabled
                                keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Keys.onReturnPressed:pane.draft.setPattern(modelData)
                                Keys.onSpacePressed:pane.draft.setPattern(modelData)
                                onTriggered:pane.draft.setPattern(modelData)
                            }
                        }
                    }
                    Repeater {
                        model:[{id:"density",label:"Density",min:0,max:1000},{id:"strength",label:"Strength",min:0,max:1000},
                            {id:"mottle",label:"Variation",min:0,max:1000},{id:"opacity",label:"Opacity",min:0,max:1000},
                            {id:"angle",label:"Direction",min:0,max:359}]
                        Item {
                            id: control
                            required property var modelData
                            readonly property int value: pane.draft[modelData.id]
                            readonly property bool angleControl:modelData.id==="angle"
                            visible:pane.draft.reliefEnabled ?
                                (modelData.id==="density"||modelData.id==="strength"||angleControl&&pane.draft.directional)
                                : !angleControl||pane.draft.directional
                            width:parent.width;height:visible?24:0
                            GohuText {
                                width: 60; height: parent.height
                                text:control.modelData.id==="mottle"&&pane.draft.pattern==="grain"?"Mottle":control.modelData.label; color: Colors.white; font.pixelSize: 10
                                verticalAlignment: Text.AlignVCenter
                            }
                            SelectorSlider {
                                objectName: "creationStationTextureSlider_"+control.modelData.id
                                x: 64; width: Math.max(1,parent.width-112); height: parent.height
                                selectorProfile: "step"; horizontalLayout: true
                                horizontalTrackInset: 1
                                minimumValue:control.modelData.min;maximumValue:control.modelData.max
                                valueStep: 1; currentValue: control.value
                                showIndexReadout: false
                                responsiveHardware: true; responsiveThumbMinLength: 9
                                accentColor: Colors.cyan
                                Accessible.name:control.modelData.label+" draft layer"
                                onValueRequested: value => pane.draft.setParameter(control.modelData.id,value)
                            }
                            GohuText {
                                anchors.right: parent.right; width: 44; height: parent.height
                                text:control.angleControl?control.value+"°":(control.value/10).toFixed(1)+"%"
                                color: Colors.cyan; font.pixelSize: 10
                                horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                    ModeButton {
                        objectName:"creationStationTextureDetails"
                        width:parent.width;height:24
                        visible:!pane.draft.reliefEnabled&&pane.draft.pattern!=="grain"
                        textOnly:true;bordered:false;labelFontSize:10
                        labelText:pane.draft.detailsOpen?"− Form / Tint":"+ Form / Tint"
                        selected:pane.draft.detailsOpen
                        Accessible.name:"Toggle selected pattern form and tint details"
                        activeFocusOnTab:visible&&enabled
                        keyboardActive:activeFocus;keyboardSelected:activeFocus
                        Keys.onReturnPressed:pane.draft.detailsOpen=!pane.draft.detailsOpen
                        Keys.onSpacePressed:pane.draft.detailsOpen=!pane.draft.detailsOpen
                        onTriggered:pane.draft.detailsOpen=!pane.draft.detailsOpen
                    }
                    Repeater {
                        model:[{id:"scale",label:"Scale",min:25,max:300,unit:"%"},
                            {id:"bend",label:"Bend",min:0,max:1000,unit:"tenth"},
                            {id:"seed",label:"Seed",min:0,max:9999,unit:""},
                            {id:"tintHue",label:"Tint Hue",min:0,max:359,unit:"°"},
                            {id:"tintStrength",label:"Tint",min:0,max:1000,unit:"tenth"}]
                        Item {
                            id:detail
                            required property var modelData
                            readonly property int value:pane.draft[modelData.id]
                            visible:!pane.draft.reliefEnabled&&pane.draft.detailsOpen&&pane.draft.pattern!=="grain"&&
                                (modelData.id!=="bend"||pane.draft.directional)
                            width:parent.width;height:visible?24:0
                            GohuText {
                                width:60;height:parent.height;text:detail.modelData.label
                                color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
                            }
                            SelectorSlider {
                                objectName:"creationStationTextureSlider_"+detail.modelData.id
                                x:64;width:Math.max(1,parent.width-112);height:parent.height
                                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                                minimumValue:detail.modelData.min;maximumValue:detail.modelData.max
                                valueStep:1;currentValue:detail.value;showIndexReadout:false
                                responsiveHardware:true;responsiveThumbMinLength:9
                                accentColor:Colors.cyan
                                Accessible.name:detail.modelData.label+" pattern detail"
                                onValueRequested:value=>pane.draft.setParameter(detail.modelData.id,value)
                            }
                            GohuText {
                                anchors.right:parent.right;width:44;height:parent.height
                                text:detail.modelData.unit==="tenth"?(detail.value/10).toFixed(1)+"%":detail.value+detail.modelData.unit
                                color:Colors.cyan;font.pixelSize:10
                                horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                            }
                        }
                    }
                    Loader {
                        active:pane.draft.reliefEnabled
                        width:parent.width
                        height:active&&item?item.implicitHeight:0
                        sourceComponent:CreationStationReliefControls {
                            width:parent.width
                            draft:pane.draft
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        flickable:workspace
        geometryMode:"viewport"
        handleStyle:"star"
        railColor:Colors.cyan;handleColor:Colors.magenta
        visible:scrollable
    }
}

