import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationTextureBuild"
    required property var draft
    required property var canvasDraft
    property real compactCatalogHeight:0
    readonly property alias compactCatalogSlot:catalogSlot
    property string previewTarget:""
    readonly property bool opticalSelected:draft.pattern==="caustics"
    readonly property bool paintSelected:draft.pattern==="paint"
    readonly property bool copperSelected:draft.pattern==="copper"
    readonly property bool printSelected:["leopard","zebra","tiger","cow"].includes(draft.pattern)
    readonly property var causticMotion:opticalSelected&&draft.reliefEnabled&&draft.causticMotionEnabled
        ?Object.assign({},draft.causticSettings,{phase:draft.causticPhase,layerId:draft.selectedLayerId}):null
    readonly property bool causticClockRunning:causticMotion!==null&&draft.causticPlaying&&visible
        &&draft.density>0&&draft.strength>0&&causticMotion.amplitude>0
    Timer {
        id:causticClock
        interval:125;repeat:true;running:pane.causticClockRunning
        property double lastTick:0
        onRunningChanged:if(running)lastTick=Date.now()
        onTriggered:{
            const now=Date.now(),elapsed=(now-lastTick)/1000;lastTick=now;
            pane.draft.advanceCaustics(elapsed);
        }
    }
    readonly property bool formAvailable:!!canvasDraft && canvasDraft.shapes.length>0
    function togglePreview(target) {
        if (!canvasDraft || (target!=="shape"&&target!=="form") || (target==="form"&&!formAvailable)) return false;
        previewTarget=previewTarget===target?"":target;
        return true;
    }
    onFormAvailableChanged:if(!formAvailable&&previewTarget==="form") previewTarget=""
    Flickable {
        id: workspace
        objectName:"creationStationTextureBuildScroll"
        anchors.fill: parent
        // The star track belongs to the stable workshop box; reserve its
        // actual geometry (not a guessed center margin) outside the viewport.
        anchors.rightMargin:workScrollRail.reservedExtent+3
        contentWidth: Math.max(width,500)
        contentHeight: Math.max(height,245+pane.compactCatalogHeight,controlsColumn.implicitHeight+12)
        clip: true
        interactive: contentWidth>width || contentHeight>height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.AutoFlickDirection
        Row {
            id:workRow
            objectName:"creationStationTextureWorkRow"
            readonly property real paneWidth:(width-spacing)/2
            width: Math.min(workspace.contentWidth-20,1000)
            height: workspace.contentHeight
            x:(workspace.contentWidth-width)/2
            spacing: 8
            SectionFrame {
                width: workRow.paneWidth
                height: Math.max(245+pane.compactCatalogHeight,workspace.height)
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                // The single persistent catalog may be visually seated here
                // in compact mode. Only preview loses this space; the first
                // pattern controls remain in the independently usable column.
                Item {
                    id:catalogSlot
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                    height:pane.compactCatalogHeight
                }
                Row {
                    id: previewModeRow
                    anchors.top:catalogSlot.bottom;anchors.topMargin:catalogSlot.height>0?4:0
                    anchors.left:parent.left;anchors.right:parent.right
                    height:24;spacing:4
                    Repeater {
                        model:[{id:"flat",label:"Flat Pattern"},{id:"relief",label:"3D Relief"}]
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationTexturePreview_"+modelData.id
                            width:(previewModeRow.width-previewModeRow.spacing)/2;height:parent.height
                            textOnly:true;bordered:false;labelFontSize:10
                            labelText:modelData.id==="relief"&&pane.opticalSelected?"Optical Light":modelData.id==="relief"&&pane.paintSelected?"3D Finish":modelData.id==="relief"&&pane.printSelected?"3D Print":modelData.id==="relief"&&pane.copperSelected?"3D Finish":modelData.label
                            selected:(modelData.id==="relief")===pane.draft.reliefEnabled
                            Accessible.name:labelText+" specimen inspection"
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function choose() {
                                forceActiveFocus();pane.draft.setReliefEnabled(modelData.id==="relief");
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
                        active:pane.previewTarget===""&&(!pane.draft.reliefEnabled||pane.opticalSelected)
                        sourceComponent:CreationStationTextureRenderer {
                            objectName:"creationStationTextureRenderer"
                            recipe:pane.draft.recipe
                            causticMotion:pane.causticMotion
                        }
                    }
                    Loader {
                        anchors.fill:parent;anchors.margins:2
                        active:pane.draft.reliefEnabled&&!pane.opticalSelected
                        sourceComponent:CreationStationMaterialRelief {
                            parameters:pane.draft.selectedResolvedLayer
                            settings:pane.draft.reliefSettings
                            motionController:pane.draft
                            canvasDraft:pane.canvasDraft
                            target:pane.previewTarget
                        }
                    }
                    Loader {
                        anchors.fill:parent
                        active:pane.previewTarget!=="" && !!pane.canvasDraft && (!pane.draft.reliefEnabled||pane.opticalSelected)
                        sourceComponent:CreationStationTextureGeometryPreview {
                            canvas:pane.canvasDraft
                            recipe:pane.draft.recipe
                            causticMotion:pane.causticMotion
                            target:pane.previewTarget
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
                        width:parent.width;height:pane.draft.reliefEnabled?54:30;wrapMode:Text.Wrap
                        text:pane.draft.reliefEnabled&&pane.draft.pattern==="waves"&&pane.draft.waterGeometry==="body"&&pane.previewTarget===""?"LIQUID BODY // CLOSED GEOMETRY":pane.opticalSelected&&pane.draft.reliefEnabled?"OPTICAL LIGHT // "+(pane.previewTarget==="form"?"FORM":pane.previewTarget==="shape"?"SHAPE":"SWATCH"):
                            pane.previewTarget==="shape"?(pane.draft.reliefEnabled?"3D SELECTED SHAPE":"SELECTED SHAPE ONLY")
                            :pane.previewTarget==="form"?(pane.draft.reliefEnabled?"3D FORM // "+pane.canvasDraft.shapes.length+" SHAPES / FILLS / CUTS; FORMAT IN 2D":"FORM // "+pane.canvasDraft.shapes.length+" SHAPES / LAYERS / CUTS")
                            :pane.draft.reliefEnabled?"SELECTED LAYER RELIEF":"MATERIAL SWATCH"
                        color:Colors.cyan;font.pixelSize:8
                    }
                }
            }
            SectionFrame {
                objectName:"creationStationTextureControlsFrame"
                width: workRow.paneWidth
                height: parent.height
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                Column {
                    id:controlsColumn
                    objectName:"creationStationTextureControlsColumn"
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
                        ModeButton {resetArtwork:true;
                            objectName: "creationStationTextureReset"
                            width: 66; height: parent.height
                            textOnly: true; bordered: false; labelText: "Reset"; labelFontSize: 10
                            activeFocusOnTab: visible && enabled
                            keyboardActive: activeFocus; keyboardSelected: activeFocus
                            Keys.onReturnPressed: pane.draft.reset()
                            Keys.onSpacePressed: pane.draft.reset()
                            onTriggered:{forceActiveFocus();pane.draft.reset()}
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
                            onTriggered:{forceActiveFocus();pane.draft.removeLayer()}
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
                            onTriggered:{forceActiveFocus();pane.draft.addLayer()}
                        }
                    }
                    CreationStationTexturePatternRail {
                        width:parent.width;height:implicitHeight
                        draft:pane.draft
                    }
                    Repeater {
                        model:[{id:"density",label:"Density",min:0,max:1000},{id:"strength",label:"Strength",min:0,max:1000},
                            {id:"mottle",label:"Variation",min:0,max:1000},{id:"opacity",label:"Opacity",min:0,max:1000},
                            {id:"angle",label:"Direction",min:0,max:359},{id:"oxidation",label:"Oxidation",min:0,max:1000}]
                        Item {
                            id: control
                            required property var modelData
                            readonly property int value: pane.draft[modelData.id]
                            readonly property bool angleControl:modelData.id==="angle"
                            visible:modelData.id==="oxidation"?pane.copperSelected:pane.copperSelected?!angleControl:pane.paintSelected?modelData.id==="opacity":pane.printSelected?true:pane.draft.reliefEnabled ?
                                (modelData.id==="density"||modelData.id==="strength"||angleControl&&pane.draft.directional)
                                : !angleControl||pane.draft.directional
                            width:parent.width;height:visible?24:0
                            GohuText {
                                width: 60; height: parent.height
                                text:control.modelData.id==="mottle"&&pane.draft.grainLike?"Mottle":control.modelData.id==="density"&&pane.copperSelected?"Grain":control.modelData.label; color: Colors.white; font.pixelSize: 10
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
                        objectName:"creationStationCopperPixelArt"
                        width:parent.width;height:24;visible:pane.copperSelected
                        textOnly:true;bordered:false;labelFontSize:10;labelText:"Pixel Art"
                        selected:pane.draft.pixelArt
                        Accessible.name:"Copper pixel-art pigment"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:{forceActiveFocus();pane.draft.setParameter("pixelArt",!selected)}
                        Keys.onReturnPressed:pane.draft.setParameter("pixelArt",!selected)
                        Keys.onSpacePressed:pane.draft.setParameter("pixelArt",!selected)
                    }
                    ModeButton {
                        objectName:"creationStationTextureDetails"
                        width:parent.width;height:24
                        visible:!pane.draft.grainLike&&!pane.paintSelected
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
                            visible:pane.draft.detailsOpen&&!pane.draft.grainLike&&!pane.paintSelected&&(!pane.draft.selectedTint||!["tintHue","tintStrength"].includes(modelData.id))&&
                                (modelData.id!=="bend"||pane.draft.bendable)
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
                        active:pane.draft.tintSupported
                        width:parent.width;height:active&&item?item.implicitHeight:0
                        sourceComponent:CreationStationMaterialTintControls {
                            width:parent.width;draft:pane.draft
                        }
                    }
                    Loader {
                        active:pane.paintSelected
                        width:parent.width;height:active&&item?item.implicitHeight:0
                        sourceComponent:CreationStationPaintControls {
                            width:parent.width;draft:pane.draft
                        }
                    }
                    Loader {
                        active:pane.draft.reliefEnabled&&!pane.opticalSelected
                        width:parent.width
                        height:active&&item?item.implicitHeight:0
                        sourceComponent:CreationStationReliefControls {
                            width:parent.width
                            draft:pane.draft
                            bodyAvailable:pane.previewTarget===""
                        }
                    }
                    Loader {
                        active:pane.draft.reliefEnabled&&pane.opticalSelected
                        width:parent.width;height:active&&item?item.implicitHeight:0
                        sourceComponent:CreationStationWaterMotionControls {
                            width:parent.width;draft:pane.draft;optical:true
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:workScrollRail
        objectName:"creationStationTextureBuildScrollbar"
        flickable:workspace
        geometryMode:"box";geometryHost:pane
        handleStyle:"star"
        railColor:Colors.cyan;handleColor:Colors.magenta
        visible:scrollable
    }
}

