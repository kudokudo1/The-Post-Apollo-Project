import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

Item {
    id: pane
    objectName: "creationStationCanvasPane"
    required property var draft
    required property var textureDraft
    property var paletteDraft:null
    required property string modeId
    property var look: null
    property var lookPalette: null
    CreationStationSvgImport {id:svgImport;draft:pane.draft}
    Keys.onPressed:event=>{
        if(!(event.modifiers&Qt.ControlModifier)||(event.modifiers&(Qt.AltModifier|Qt.MetaModifier)))return;
        const focused=pane.Window.window?.activeFocusItem;
        if(focused&&focused.cursorPosition!==undefined&&focused.selectionStart!==undefined)return;
        if(event.key===Qt.Key_Plus||event.key===Qt.Key_Equal){previewArea.zoom(1);event.accepted=true;}
        else if(event.key===Qt.Key_Minus){previewArea.zoom(-1);event.accepted=true;}
        else if(event.key===Qt.Key_0){previewArea.zoom(0);event.accepted=true;}
    }
    property bool drawMounted:false
    onModeIdChanged:if(modeId==="draw")drawMounted=true
    Loader {
        anchors.fill:parent
        visible:pane.modeId==="draw"
        active:pane.modeId==="draw"||pane.drawMounted
        sourceComponent:CreationStationDrawPane {draft:pane.draft;enabled:!pane.look&&pane.modeId==="draw"}
    }
    Flickable {
        id: workspace
        visible:pane.modeId!=="draw"
        anchors.fill:parent
        contentWidth:Math.max(width,570)
        contentHeight:Math.max(height,pane.modeId==="holes"?330:pane.modeId==="layers"?220:pane.draft.cornerMode==="star"?370:246)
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
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:canvasHistory.left;anchors.rightMargin:4
                    height:canvasHistory.height;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
                    text:pane.look?"PREVIEW // SHARED LOOK DRAFT":"PREVIEW // DRAFT"
                    font.pixelSize:10;color:Colors.white
                }
                CreationStationEditorHistoryButtons {
                    id:canvasHistory;namePrefix:"creationStationCanvasHistory";owner:pane.draft
                    anchors.top:parent.top;anchors.right:parent.right;height:20
                }
                Item {
                    id: previewArea
                    objectName:"creationStationCanvasPreviewArea"
                    anchors.top:heading.bottom;anchors.topMargin:5
                    anchors.bottom: readout.top;anchors.bottomMargin:5
                    anchors.left:parent.left;anchors.right:parent.right
                    // Only display scale is constrained by the preview box.
                    // Logical dimensions and native corner radius stay exact.
                    property var fixedCamera:null
                    property real zoomFactor:1
                    clip:true
                    function zoom(direction) {
                        if(transform.interacting||formatTransform.interacting)return false;
                        if(direction===0){zoomFactor=1;fixedCamera=null;return true;}
                        const next=Math.max(.25,Math.min(8,zoomFactor*Math.pow(1.25,direction)));
                        if(next===zoomFactor)return false;
                        const c=camera;
                        fixedCamera={cx:c.cx,cy:c.cy,scale:Math.min(4,fitCamera.scale*next)};
                        zoomFactor=next;
                        return true;
                    }
                    readonly property var fitCamera:({cx:pane.draft.bounds.centerX,cy:pane.draft.bounds.centerY,
                        scale:Math.max(0,Math.min(1,(width-24)/pane.draft.bounds.width,(height-24)/pane.draft.bounds.height))})
                    readonly property var camera:fixedCamera||fitCamera
                    readonly property real previewScale:camera.scale
                    function beginTransform(){if(!fixedCamera)fixedCamera=Object.assign({},camera);}
                    function endTransform(){
                        const b=pane.draft.bounds,c=camera;
                        if(zoomFactor===1&&((b.left-c.cx)*c.scale< -width/2+8||(b.right-c.cx)*c.scale>width/2-8
                            ||(b.top-c.cy)*c.scale< -height/2+8||(b.bottom-c.cy)*c.scale>height/2-8))fixedCamera=null;
                    }
                    onWidthChanged:if(!transform.interacting&&!formatTransform.interacting){fixedCamera=null;zoomFactor=1;}
                    onHeightChanged:if(!transform.interacting&&!formatTransform.interacting){fixedCamera=null;zoomFactor=1;}
                    Connections {target:pane.draft;function onBoundsChanged(){if(!transform.interacting&&!formatTransform.interacting&&previewArea.fixedCamera)previewArea.endTransform();}}
                    CreationStationNegativeSurface {
                        id: specimen
                        objectName:"creationStationCanvasSpecimen"
                        x:previewArea.width/2+(pane.draft.baseShape.centerX-previewArea.camera.cx-pane.draft.baseShape.logicalWidth/2)*previewArea.previewScale
                        y:previewArea.height/2+(pane.draft.baseShape.centerY-previewArea.camera.cy-pane.draft.baseShape.logicalHeight/2)*previewArea.previewScale
                        width:pane.draft.baseShape.logicalWidth*previewArea.previewScale
                        height:pane.draft.baseShape.logicalHeight*previewArea.previewScale
                        negativeHoles:pane.draft.baseShape.negativeHoles
                        ellipseClip:pane.draft.baseShape.ellipse===true
                        polygonClipSides:pane.draft.baseShape.polygonSides||0
                        readonly property bool independentPositive:pane.draft.baseShape.positiveLayers.some(layer=>(layer.contour&&layer.contour!=="inherit")||(layer.centerX??500)!==500||(layer.centerY??500)!==500)
                        roundedClipRadius:(independentPositive||pane.draft.baseShape.format?.verticalDividers?.length)?pane.draft.baseShape.cornerRadius*previewArea.previewScale:0
                        chamferClipCut:(independentPositive||pane.draft.baseShape.format?.verticalDividers?.length)?pane.draft.baseShape.chamferCut*previewArea.previewScale:0
                        starClipPoints:pane.draft.baseShape.starPoints||0
                        starClipInner:pane.draft.baseShape.starInner||453
                        starClipCurved:pane.draft.baseShape.starCurved!==false
                        appearanceRevision:[pane.draft.baseShape,pane.paletteDraft?.document,pane.look?.sections,pane.lookPalette,basePositive.textureRevisions,lookPositive.textureRevisions]
                        readonly property real radius:baseFrame.radius
                        readonly property real chamferCut:baseFrame.chamferCut
                        readonly property real effectiveChamferCut:baseFrame.effectiveChamferCut
                        readonly property bool chamfered:baseFrame.chamfered
                        readonly property bool elliptical:baseFrame.elliptical
                        readonly property int effectivePolygonSides:baseFrame.effectivePolygonSides
                        SurfaceFrame {
                            id:baseFrame
                            objectName:"creationStationCanvasFormatFrame_base"
                            anchors.fill:parent
                            visible:!pane.look&&!pane.draft.baseShape.vectorContour
                            radius:pane.draft.baseShape.cornerRadius*previewArea.previewScale
                            chamferCut:pane.draft.baseShape.chamferCut*previewArea.previewScale
                            ellipse:specimen.ellipseClip
                            polygonSides:specimen.polygonClipSides
                            starPoints:specimen.starClipPoints
                            starInner:specimen.starClipInner
                            starCurved:specimen.starClipCurved
                            fillColor:Colors.dark
                            borderColor:Format.borderColor(pane.draft.baseShape,Colors.white)
                            borderWidth:Format.borderWidth(pane.draft.baseShape,previewArea.previewScale,1)
                            fillOpacity:1
                            Loader {
                                anchors.fill:parent
                                active:pane.draft.baseShape.textureEnabled && pane.draft.baseShape.appliedTexture!==null
                                sourceComponent:CreationStationTextureRenderer {
                                    objectName:"creationStationCanvasAppliedTexture"
                                    grainObjectName:"creationStationCanvasAppliedGrain"
                                    recipe:pane.draft.baseShape.appliedTexture
                                    paletteDraft:pane.paletteDraft
                                    chamferCut:specimen.effectiveChamferCut
                                    roundedRadius:specimen.chamfered?0:specimen.radius
                                }
                            }
                            CreationStationPositiveRenderer {
                                id:basePositive
                                anchors.fill:parent
                                shapeId:"base"
                                paletteDraft:pane.paletteDraft
                                layers:pane.draft.baseShape.positiveLayers
                                ellipse:specimen.elliptical
                                polygonSides:specimen.effectivePolygonSides
                                starPoints:specimen.starClipPoints
                                starInner:specimen.starClipInner
                                starCurved:specimen.starClipCurved
                                cornerRadius:specimen.radius
                                chamferCut:specimen.effectiveChamferCut
                            }
                            Loader {
                                anchors.fill:parent
                                active:!pane.look && Format.hasDecoration(pane.draft.baseShape)
                                sourceComponent:CreationStationCanvasFormatDecoration {
                                    shape:pane.draft.baseShape
                                    previewScale:previewArea.previewScale
                                    ink:baseFrame.borderColor
                                }
                            }
                        }
                        Loader {
                            anchors.fill:parent
                            active:!!pane.draft.baseShape.vectorContour
                            sourceComponent:CreationStationVectorContour {recipe:pane.draft.baseShape.vectorContour}
                        }
                        Loader {
                            x:0; y:0
                            width:specimen.width; height:specimen.height
                            active:!!pane.look && !!pane.lookPalette && !pane.draft.baseShape.vectorContour
                            sourceComponent:CreationStationLookSpecimen {
                                look:pane.look.sections
                                palette:pane.lookPalette
                                formatShape:pane.draft.baseShape
                                formatScale:previewArea.previewScale
                                radius:pane.draft.baseShape.cornerRadius*previewArea.previewScale
                                cornerCut:pane.draft.baseShape.chamferCut*previewArea.previewScale
                                ellipseContour:specimen.ellipseClip
                                polygonContourSides:specimen.polygonClipSides
                                starContourPoints:specimen.starClipPoints
                                starContourInner:specimen.starClipInner
                                starContourCurved:specimen.starClipCurved
                                textureRecipe:pane.draft.baseShape.textureEnabled?pane.draft.baseShape.appliedTexture:null
                            }
                        }
                        CreationStationPositiveRenderer {
                            id:lookPositive
                            x:1; y:1
                            width:Math.max(0,specimen.width-2);height:Math.max(0,specimen.height-2)
                            visible:!!pane.look && !!pane.lookPalette && !pane.draft.baseShape.vectorContour
                            shapeId:"base"
                                paletteDraft:pane.paletteDraft
                            layers:visible?pane.draft.baseShape.positiveLayers:[]
                            ellipse:specimen.elliptical
                            polygonSides:specimen.effectivePolygonSides
                            starPoints:specimen.starClipPoints
                            starInner:specimen.starClipInner
                            starCurved:specimen.starClipCurved
                            cornerRadius:Math.max(0,specimen.radius-1)
                            chamferCut:Math.max(0,specimen.effectiveChamferCut-(2-Math.SQRT2))
                        }
                        Loader {
                            anchors.fill:parent
                            active:!!pane.look && !!pane.lookPalette && Format.hasDecoration(pane.draft.baseShape)
                            sourceComponent:CreationStationCanvasFormatDecoration {
                                shape:pane.draft.baseShape
                                previewScale:previewArea.previewScale
                                ink:Format.borderColor(pane.draft.baseShape,pane.lookPalette[pane.look.sections.canvas.borderRole])
                            }
                        }
                    }
                    Repeater {
                        model:pane.draft.maxShapes-1
                        Loader {
                            id: shapeSlot
                            required property int index
                            readonly property var shape:pane.draft.shapes[index+1]||null
                            active:shape!==null
                            sourceComponent:CreationStationNegativeSurface {
                                id: extraShape
                                readonly property var shape:shapeSlot.shape||pane.draft.baseShape
                                objectName:"creationStationCanvasSpecimen_"+shape.id
                                x:previewArea.width/2+(shape.centerX-previewArea.camera.cx-shape.logicalWidth/2)*previewArea.previewScale
                                y:previewArea.height/2+(shape.centerY-previewArea.camera.cy-shape.logicalHeight/2)*previewArea.previewScale
                                width:shape.logicalWidth*previewArea.previewScale
                                height:shape.logicalHeight*previewArea.previewScale
                                negativeHoles:shape.negativeHoles
                                ellipseClip:shape.ellipse===true
                                polygonClipSides:shape.polygonSides||0
                                readonly property bool independentPositive:shape.positiveLayers.some(layer=>(layer.contour&&layer.contour!=="inherit")||(layer.centerX??500)!==500||(layer.centerY??500)!==500)
                                roundedClipRadius:(independentPositive||shape.format?.verticalDividers?.length)?shape.cornerRadius*previewArea.previewScale:0
                                chamferClipCut:(independentPositive||shape.format?.verticalDividers?.length)?shape.chamferCut*previewArea.previewScale:0
                                starClipPoints:shape.starPoints||0
                                starClipInner:shape.starInner||453
                                starClipCurved:shape.starCurved!==false
                                appearanceRevision:[shape,pane.paletteDraft?.document,extraPositive.textureRevisions]
                                readonly property real radius:extraFrame.radius
                                readonly property real chamferCut:extraFrame.chamferCut
                                readonly property real effectiveChamferCut:extraFrame.effectiveChamferCut
                                readonly property bool chamfered:extraFrame.chamfered
                                readonly property bool elliptical:extraFrame.elliptical
                                readonly property int effectivePolygonSides:extraFrame.effectivePolygonSides
                                Loader {
                                    anchors.fill:parent
                                    active:!!extraShape.shape.vectorContour
                                    sourceComponent:CreationStationVectorContour {recipe:extraShape.shape.vectorContour}
                                }
                                SurfaceFrame {
                                    id:extraFrame
                                    objectName:"creationStationCanvasFormatFrame_"+extraShape.shape.id
                                    anchors.fill:parent
                                    visible:!shape.vectorContour
                                    radius:shape.cornerRadius*previewArea.previewScale
                                    chamferCut:shape.chamferCut*previewArea.previewScale
                                    ellipse:extraShape.ellipseClip
                                    polygonSides:extraShape.polygonClipSides
                                    starPoints:extraShape.starClipPoints
                                    starInner:extraShape.starClipInner
                                    starCurved:extraShape.starClipCurved
                                    fillColor:Colors.dark
                                    borderColor:Format.borderColor(extraShape.shape,Colors.white)
                                    borderWidth:Format.borderWidth(extraShape.shape,previewArea.previewScale,1)
                                    fillOpacity:1
                                    Loader {
                                        anchors.fill:parent
                                        active:extraShape.shape.textureEnabled&&extraShape.shape.appliedTexture!==null
                                        sourceComponent:CreationStationTextureRenderer {
                                            objectName:"creationStationCanvasAppliedTexture_"+extraShape.shape.id
                                            grainObjectName:"creationStationCanvasAppliedGrain_"+extraShape.shape.id
                                            recipe:extraShape.shape.appliedTexture
                                            paletteDraft:pane.paletteDraft
                                            chamferCut:extraShape.effectiveChamferCut
                                            roundedRadius:extraShape.chamfered?0:extraShape.radius
                                        }
                                    }
                                    CreationStationPositiveRenderer {
                                        id:extraPositive
                                        anchors.fill:parent
                                        shapeId:extraShape.shape.id
                                        paletteDraft:pane.paletteDraft
                                        layers:extraShape.shape.positiveLayers
                                        ellipse:extraShape.elliptical
                                        polygonSides:extraShape.effectivePolygonSides
                                        starPoints:extraShape.starClipPoints
                                        starInner:extraShape.starClipInner
                                        starCurved:extraShape.starClipCurved
                                        cornerRadius:extraShape.radius
                                        chamferCut:extraShape.effectiveChamferCut
                                    }
                                    Loader {
                                        anchors.fill:parent
                                        active:Format.hasDecoration(extraShape.shape)
                                        sourceComponent:CreationStationCanvasFormatDecoration {
                                            shape:extraShape.shape
                                            previewScale:previewArea.previewScale
                                            ink:extraFrame.borderColor
                                        }
                                    }
                                }
                            }
                        }
                    }
                    DropArea {
                        anchors.fill:parent
                        enabled:!pane.look&&!svgImport.picking
                        onEntered:drag=>{if(!svgImport.localPath(drag.urls))drag.accepted=false;}
                        onDropped:drop=>{
                            const path=svgImport.localPath(drop.urls);
                            if(path&&svgImport.choose(path))drop.acceptProposedAction();
                        }
                    }
                    CreationStationCanvasFormatTransform {
                        id:formatTransform
                        anchors.fill:parent;z:30
                        visible:pane.modeId==="format"&&!!formatLoader.item
                        draft:pane.draft;formatPane:formatLoader.item
                        preview:previewArea;camera:previewArea.camera
                        onBeginCamera:previewArea.beginTransform()
                        onEndCamera:previewArea.endTransform()
                    }
                    CreationStationCanvasTransformOverlay {
                        id:transform
                        anchors.fill:parent;z:20
                        draft:pane.draft;modeId:pane.modeId;camera:previewArea.camera
                        onBeginCamera:previewArea.beginTransform()
                        onEndCamera:previewArea.endTransform()
                    }
                }
                GohuText {
                    id: readout
                    objectName:"creationStationCanvasPreviewReadout"
                    anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                    horizontalAlignment:Text.AlignHCenter
                    font.pixelSize:10;color:Colors.cyan
                    text:(pane.draft.selectedShapeId==="base"?"BASE":pane.draft.selectedShapeId.toUpperCase())+" // "+pane.draft.logicalWidth+" × "+pane.draft.logicalHeight+(pane.draft.cornerMode==="vector"?" // VECTOR":pane.draft.cornerMode==="star"?" // STAR "+pane.draft.starPoints:pane.draft.cornerMode==="ellipse"?" // ELLIPSE":pane.draft.cornerMode==="polygon"?" // "+pane.draft.polygonSides+" SIDES":pane.draft.cornerMode==="chamfered"?" // CUT "+pane.draft.chamferCut:" // R "+pane.draft.cornerRadius)
                        +" // "+pane.draft.centerX+", "+pane.draft.centerY+" // "+Math.round(previewArea.previewScale*100)+"%"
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
                    id:formatLoader
                    anchors.fill:parent
                    active:pane.modeId==="format"&&!pane.draft.vectorContour
                    sourceComponent:CreationStationCanvasFormatPane {
                        draft:pane.draft
                        paletteDraft:pane.paletteDraft
                    }
                }
                Loader {
                    anchors.fill:parent
                    active:pane.modeId==="holes"&&!pane.draft.vectorContour
                    sourceComponent:CreationStationNegativePane { draft:pane.draft }
                }
                Loader {
                    anchors.fill:parent
                    active:pane.modeId==="layers"&&!pane.draft.vectorContour
                    sourceComponent:CreationStationPositivePane {
                        textureDraft:pane.textureDraft
                        draft:pane.draft
                        paletteDraft:pane.paletteDraft
                    }
                }
                GohuText {
                    anchors.fill:parent;anchors.margins:12
                    visible:!!pane.draft.vectorContour&&pane.modeId!=="shape"
                    text:"IMPORTED VECTOR CONTOUR // SOURCE FILL RULE RETAINED\nShape dimensions, position and solid fill are editable. Built-in layer, hole, texture and format tools are not yet admitted for imported path geometry."
                    color:Colors.orange;font.pixelSize:11;wrapMode:Text.WordWrap;textFormat:Text.PlainText
                }
                Loader {
                    anchors.fill:parent
                    active:pane.modeId==="shape"
                    sourceComponent: SectionFrame {
                        objectName:"creationStationCanvasShapeTools"
                        inset:6;fillColor:Colors.black;fillOpacity:.4
                        borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                        Row {
                            id:shapeActions
                            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                            height:26;spacing:3
                            ModeButton {
                                objectName:"creationStationCanvasImportSvg"
                                width:(parent.width-parent.spacing)/2;height:parent.height
                                textOnly:true;labelText:"IMPORT SVG";labelFontSize:10
                                enabled:!svgImport.picking&&!pane.look
                                onTriggered:svgImport.choose("")
                            }
                            ActionButton {
                            id: applyTextureButton
                            objectName:"creationStationCanvasApplyTexture"
                            width:(parent.width-parent.spacing)/2;height:parent.height
                            label:"Texture"
                            selected:pane.draft.textureEnabled
                            accentColor:Colors.cyan
                            acceptedButtons:Qt.LeftButton
                            enabled:!pane.draft.vectorContour&&(pane.draft.textureEnabled || !!pane.textureDraft)
                            activeFocusOnTab:visible&&enabled
                            keyboardSelected:activeFocus
                            keyboardActivationSignal:"leftClicked"
                            Accessible.name:"Texture preview: "+(selected?"on; turn off":"off; turn on with current Magick recipe")
                            Keys.onReturnPressed:if(enabled) pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                            Keys.onSpacePressed:if(enabled) pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                            onLeftClicked:pane.draft.toggleTexture(pane.textureDraft ? pane.textureDraft.recipe : null)
                            }
                        }
                        Column {
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            anchors.bottom:shapeActions.top;anchors.bottomMargin:4
                            spacing:3
                            GohuText {
                                text:"SHAPE // REGISTERED SURFACES"
                                color:Colors.white;font.pixelSize:10
                            }
                            Row {
                                id:shapeRail
                                width:parent.width;height:24;spacing:3
                                ModeButton {
                                    objectName:"creationStationCanvasRemoveShape"
                                    width:24;height:parent.height;textOnly:true;bordered:false
                                    labelText:"−";labelFontSize:14
                                    enabled:pane.draft.selectedShapeId!=="base";opacity:enabled?1:.35
                                    Accessible.name:"Remove selected shape"
                                    activeFocusOnTab:visible&&enabled
                                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                                    Keys.onReturnPressed:pane.draft.removeShape()
                                    Keys.onSpacePressed:pane.draft.removeShape()
                                    onTriggered:pane.draft.removeShape()
                                }
                                Repeater {
                                    model:pane.draft.shapes.length
                                    ModeButton {
                                        required property int index
                                        readonly property string shapeId:pane.draft.shapes[index]?.id||"base"
                                        objectName:"creationStationCanvasShape_"+shapeId
                                        width:(shapeRail.width-96-shapeRail.spacing*(pane.draft.shapes.length+1))/pane.draft.shapes.length
                                        height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                                        labelText:index===0?"Base":shapeId.slice(6)
                                        selected:pane.draft.selectedShapeId===shapeId
                                        Accessible.name:index===0?"Select base shape":"Select "+shapeId
                                        activeFocusOnTab:visible&&enabled
                                        keyboardActive:activeFocus;keyboardSelected:activeFocus
                                        Keys.onReturnPressed:pane.draft.selectShape(shapeId)
                                        Keys.onSpacePressed:pane.draft.selectShape(shapeId)
                                        onTriggered:pane.draft.selectShape(shapeId)
                                    }
                                }
                                ModeButton {
                                    objectName:"creationStationCanvasAddShape"
                                    width:72;height:parent.height;textOnly:true;bordered:false;labelFontSize:10
                                    labelText:"Add Shape"
                                    enabled:pane.draft.shapes.length<pane.draft.maxShapes;opacity:enabled?1:.35
                                    Accessible.name:"Add independent outer shape"
                                    activeFocusOnTab:visible&&enabled
                                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                                    Keys.onReturnPressed:pane.draft.addShape()
                                    Keys.onSpacePressed:pane.draft.addShape()
                                    onTriggered:pane.draft.addShape()
                                }
                            }
                            Row {
                                width:parent.width;height:visible?24:0;spacing:5;visible:!pane.draft.vectorContour
                                Repeater {
                                    model:[{id:"rounded",label:"Radius"},{id:"chamfered",label:"Chamfered"},{id:"ellipse",label:"Ellipse"},{id:"polygon",label:"Polygon"},{id:"star",label:"Star"}]
                                    ModeButton {
                                        required property var modelData
                                        objectName:"creationStationCanvasCorner_"+modelData.id
                                        width:(parent.width-4*parent.spacing)/5;height:parent.height
                                        textOnly:true;bordered:false;labelFontSize:10
                                        labelText:modelData.label
                                        selected:modelData.id==="rounded"?["square","rounded"].includes(pane.draft.cornerMode):pane.draft.cornerMode===modelData.id
                                        activeFocusOnTab:visible&&enabled
                                        keyboardActive:activeFocus;keyboardSelected:activeFocus
                                        Accessible.name:modelData.label
                                        Keys.onReturnPressed:if(!selected) pane.draft.chooseCorners(modelData.id)
                                        Keys.onSpacePressed:if(!selected) pane.draft.chooseCorners(modelData.id)
                                        onTriggered:if(!selected) pane.draft.chooseCorners(modelData.id)
                                    }
                                }
                            }
                            Row {
                                width:parent.width;height:visible?24:0;spacing:4;visible:!!pane.draft.vectorContour
                                GohuText {text:"FILL";color:Colors.cyan;font.pixelSize:10;anchors.verticalCenter:parent.verticalCenter}
                                SurfaceFrame {
                                    width:Math.max(50,parent.width-106);height:parent.height;fillColor:Colors.black;borderColor:Colors.cyan
                                    PromptCompactInput {
                                        id:vectorColor;objectName:"creationStationVectorFill"
                                        anchors.fill:parent;anchors.margins:3
                                        text:pane.draft.vectorContour?.color??""
                                        color:Colors.white;font.pixelSize:10;maximumLength:7;useNativeCaret:false
                                        accessibleName:"Imported vector fill color"
                                    }
                                }
                                ModeButton {
                                    objectName:"creationStationVectorSetFill"
                                    width:60;height:parent.height;textOnly:true;labelText:"SET";labelFontSize:10
                                    onTriggered:pane.draft.setVectorColor(vectorColor.text)
                                }
                            }
                            GohuText {
                                width:parent.width;visible:!!pane.draft.vectorContour
                                text:"VECTOR // "+(pane.draft.vectorContour?.fillRule??"")+" // "+(pane.draft.vectorContour?.commands?.length??0)+" COMMANDS"
                                color:Colors.orange;font.pixelSize:10;textFormat:Text.PlainText
                            }
                            ModeButton {
                                objectName:"creationStationCanvasStarCurved"
                                visible:pane.draft.cornerMode==="star"
                                width:parent.width;height:visible?24:0;textOnly:true;bordered:false;labelFontSize:10
                                labelText:pane.draft.starCurved?"Curved Star":"Straight Star"
                                selected:pane.draft.starCurved
                                Accessible.name:"Toggle curved or straight star"
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Keys.onReturnPressed:pane.draft.setStarCurved(!pane.draft.starCurved)
                                Keys.onSpacePressed:pane.draft.setStarCurved(!pane.draft.starCurved)
                                onTriggered:pane.draft.setStarCurved(!pane.draft.starCurved)
                            }
                            Repeater {
                                model:[{id:"width",label:"Width"},{id:"height",label:"Height"},{id:"corner",label:"Radius"},{id:"inner",label:"Inner"},{id:"x",label:"X"},{id:"y",label:"Y"}]
                                Item {
                                    id: row
                                    required property var modelData
                                    readonly property string controlId:modelData.id==="corner"?(pane.draft.cornerMode==="star"?"points":pane.draft.cornerMode==="polygon"?"sides":pane.draft.cornerMode==="chamfered"?"cut":"radius"):modelData.id
                                    readonly property string controlLabel:controlId==="points"?"Points":controlId==="sides"?"Sides":controlId==="cut"?"Cut":modelData.label
                                    readonly property bool offsetControl:controlId==="x"||controlId==="y"
                                    readonly property int value:controlId==="width"?pane.draft.logicalWidth:controlId==="height"?pane.draft.logicalHeight:controlId==="x"?pane.draft.centerX:controlId==="y"?pane.draft.centerY:controlId==="points"?pane.draft.starPoints:controlId==="inner"?pane.draft.starInner:controlId==="sides"?pane.draft.polygonSides:controlId==="cut"?pane.draft.chamferCut:pane.draft.cornerRadius
                                    readonly property int minimum:controlId==="width"?pane.draft.minWidth:controlId==="height"?pane.draft.minHeight:controlId==="x"?-pane.draft.maxOffsetX:controlId==="y"?-pane.draft.maxOffsetY:controlId==="points"||controlId==="sides"?3:controlId==="inner"?100:controlId==="cut"?1:0
                                    readonly property int maximum:modelData.id==="width"?pane.draft.maxWidth:modelData.id==="height"?pane.draft.maxHeight:controlId==="x"?pane.draft.maxOffsetX:controlId==="y"?pane.draft.maxOffsetY:controlId==="points"?pane.draft.maxStarPoints:controlId==="inner"?950:controlId==="sides"?pane.draft.maxPolygonSides:pane.draft.maxRadius
                                    visible:(!pane.draft.vectorContour||!["corner","inner"].includes(modelData.id))&&(modelData.id!=="corner"||pane.draft.cornerMode!=="ellipse")&&(modelData.id!=="inner"||pane.draft.cornerMode==="star")
                                    width:parent.width;height:visible?25:0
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
                                            if(row.offsetControl) pane.draft.setOffset(row.controlId,value);
                                            else if(row.controlId==="radius") pane.draft.setRadius(value);
                                            else if(row.controlId==="cut") pane.draft.setChamfer(value);
                                            else if(row.controlId==="sides") pane.draft.setPolygonSides(value);
                                            else if(row.controlId==="points") pane.draft.setStarPoints(value);
                                            else if(row.controlId==="inner") pane.draft.setStarInner(value);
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
