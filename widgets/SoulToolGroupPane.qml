import QtQuick
import QtQuick.Controls as Controls
import "../components"
Item{
    id:root
    objectName:slidersOnly?"soulToolSlidersPane":"soulToolGroupPane"
    property bool slidersOnly:false
    required property var draft
    required property var doc
    property var artworkViewport:null
    readonly property string key:draft.paneOneActiveButton
    readonly property bool region:["2:0","2:1","2:2","2:3","2:4"].includes(key)
    readonly property bool wand:key==="2:1"||key==="2:2"
    readonly property var measurements:draft.measurementDraft
    readonly property var measurement:measurements.record(doc?.selectedId??"",key==="3:4"?"protractor":"angle")
    readonly property bool numericTools:ink||wand||(key==="2:4"&&["polygon","star"].includes(draft.selectionShapeMode))||["2:3","3:2","3:3","3:5"].includes(key)||(doc.transformActive&&["scale","free"].includes(doc.transformDraft.mode))
    readonly property bool ink:["pixel","1:0","1:1","1:2","1:3","1:4","1:5","1:6","3:1"].includes(key)
    readonly property string title:({"pixel":"Pixel Brush","1:0":"Pen","1:1":"Pencil","1:2":"Brush","1:3":"Eraser","1:4":"Spray Paint","2:0":"Lasso","2:1":"Magick Wand","2:2":"Bucket","2:3":"Gradient","2:4":"Shape Selector","3:1":"Figure","1:5":"Magick FX","1:6":"Blend","1:7":"Mesh Transform","3:0":"Select","3:2":"Text","3:3":"Text Bubble","3:4":"Protractor","3:5":"Angle Selector","3:6":"Hand","3:7":"Eyedropper"})[key]??"Tool Group"
    readonly property bool scroll:body.implicitHeight>height
    onKeyChanged:Qt.callLater(()=>{viewport.contentY=0;})
    onSlidersOnlyChanged:Qt.callLater(()=>{viewport.contentY=0;})
    clip:true
    component Readback:GohuText{width:parent.width;height:16;font.pixelSize:9;color:Colors.white;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
    component Choice:Controls.ComboBox{
        id:choice
        width:parent.width;height:22;font.pixelSize:9;leftPadding:2;rightPadding:10
        background:Rectangle{color:Colors.black;border.width:1;border.color:Colors.rose}
        contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
        popup.width:Math.max(110,width)
    }
    Flickable{
        id:viewport;objectName:"soulToolGroupViewport";anchors.fill:parent;anchors.rightMargin:root.scroll&&root.width>=34?17:0
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:viewport.width;spacing:2
            Readback{text:root.doc.transformActive?(root.doc.transformDraft.linked?"Linked Layer Move":root.doc.transformDraft.mode==="mesh"?"Mesh Transform":"Selection Transform"):root.title;color:Colors.yellow}
            Readback{visible:!root.slidersOnly&&root.key==="pixel";text:"Grid-snapped square pixels · no antialiasing"}
            Readback{visible:root.slidersOnly&&!root.numericTools;text:"No sliders for this tool"}
            Loader {
                objectName:root.key==="1:5"?"soulStampShape":"soulBrushChoices"
                width:parent.width
                active:!root.slidersOnly&&!root.doc.transformActive&&["pixel","1:0","1:1","1:2","1:3","1:4","1:5"].includes(root.key)
                visible:active
                sourceComponent:SoulBrushChoicePane{width:body.width;draft:root.draft;doc:root.doc;toolKey:root.key}
            }
            Row{visible:!root.slidersOnly&&!!root.artworkViewport&&(!!root.doc.activeRegion||root.doc.linkedLayerCount>1)&&!root.doc.transformActive;width:parent.width;spacing:2
                ModeButton{visible:!root.slidersOnly;width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Move";onTriggered:root.artworkViewport.moveSelection()}
                ModeButton{visible:!root.slidersOnly;width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Scale";enabled:root.doc.linkedLayerCount<2;Accessible.description:enabled?"":"Linked groups currently support whole-layer Move only";onTriggered:root.artworkViewport.scaleRotateSelection()}
                ModeButton{visible:!root.slidersOnly;width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Free";enabled:root.doc.linkedLayerCount<2;Accessible.description:enabled?"":"Linked groups currently support whole-layer Move only";onTriggered:root.artworkViewport.freeTransformSelection()}
            }
            Loader{width:parent.width;active:root.doc.transformActive
                sourceComponent:Column{
                    width:body.width;spacing:2
                    Readback{visible:!root.slidersOnly;text:root.doc.transformDraft.linked?"Drag "+root.doc.transformDraft.receipt.ids.length+" linked layers · "+root.doc.transformDraft.dx+", "+root.doc.transformDraft.dy+" px":root.doc.transformDraft.mode==="mesh"?"Drag "+root.doc.transformDraft.nodes.length+" "+(root.doc.transformDraft.mesh?.kind==="contour"?"contour":"grid")+" points":"Drag to move · "+root.doc.transformDraft.dx+", "+root.doc.transformDraft.dy+" px"}
                    ModeButton{resetArtwork:true;objectName:"soulMeshReset";visible:!root.slidersOnly&&root.doc.transformDraft.mode==="mesh";width:parent.width;height:22;textOnly:true;labelText:"Reset mesh";onTriggered:root.doc.resetMesh()}
                    Repeater{model:!root.slidersOnly?[]:root.doc.transformDraft.mode==="free"?[{key:"sx",name:"Width %",lo:10,hi:400},{key:"sy",name:"Height %",lo:10,hi:400},{key:"angle",name:"Angle °",lo:-180,hi:180},{key:"shear",name:"Shear %",lo:-150,hi:150}]:root.doc.transformDraft.mode==="scale"?[{key:"sx",name:"Scale %",lo:10,hi:400},{key:"angle",name:"Angle °",lo:-180,hi:180}]:[]
                        delegate:Column{required property var modelData;width:parent.width
                            Readback{visible:root.slidersOnly;text:parent.modelData.name+" "+root.doc.transformDraft[parent.modelData.key]}
                            SelectorSlider{visible:root.slidersOnly;objectName:"soulTransform_"+parent.modelData.key;width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:parent.modelData.lo;maximumValue:parent.modelData.hi;valueStep:1;currentValue:root.doc.transformDraft[parent.modelData.key];onValueRequested:value=>{const key=parent.modelData.key,k={};k[key]=Math.round(value);if(key==="sx"&&root.doc.transformDraft.mode==="scale")k.sy=k.sx;root.doc.updateTransform(k);}}
                        }
                    }
                    Row{visible:!root.slidersOnly;width:parent.width;spacing:2
                        ModeButton{visible:!root.slidersOnly;objectName:"soulTransformApply";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"Apply";enabled:root.doc.transformDraft.marks.length>0;onTriggered:root.doc.applyTransform()}
                        SoulCancelButton{visible:!root.slidersOnly;objectName:"soulTransformCancel";width:(parent.width-2)/2;height:22;label:"Cancel";onTriggered:root.doc.cancelTransform()}
                    }
                }
            }
            Readback{visible:!root.slidersOnly&&root.key==="1:6";text:"Drag to carry actual pigment"}
            Readback{visible:root.key==="1:6";text:"Width = brush size · Opacity = strength"}
            ModeButton{objectName:"soulMeshBegin";visible:!root.slidersOnly&&root.key==="1:7"&&!root.doc.transformActive;enabled:!!root.doc.activeRegion;labelText:"Edit mesh";textOnly:true;width:parent.width;height:22;onTriggered:root.artworkViewport.meshTransformSelection()}
            Readback{visible:!root.slidersOnly&&root.key==="1:7"&&!root.doc.activeRegion;text:"Select artwork first"}
            Readback{visible:!root.slidersOnly&&root.key==="3:0";text:"Select visible artwork · topmost pixel"}
            Readback{visible:!root.slidersOnly&&root.key==="3:6";text:"Drag to pan"}
            Loader{
                width:parent.width;active:!root.slidersOnly&&root.key==="3:7"
                sourceComponent:SoulDesktopEyedropper{width:body.width;draft:root.draft;doc:root.doc}
            }
            Readback{visible:!root.slidersOnly&&root.region&&!!root.doc&&(root.doc.boardWidth(root.doc.selectedBoard)>512||root.doc.boardHeight(root.doc.selectedBoard)>512);text:"Bounded page selection / tiled flood";color:Colors.yellow}
            Loader{
                width:parent.width;active:root.ink||root.key==="2:3"||root.key==="2:2"
                sourceComponent:Column{
                    width:body.width;spacing:1
                    Repeater{model:root.slidersOnly&&root.key==="1:5"?[{name:"Spacing %",key:"stampSpacing",lo:10,hi:200},{name:"Density",key:"stampDensity",lo:1,hi:4},{name:"Scatter %",key:"stampScatter",lo:0,hi:100},{name:"Rotation °",key:"stampRotation",lo:-180,hi:180},{name:"Jitter °",key:"stampJitter",lo:0,hi:180}]:[]
                        delegate:Column{required property var modelData;width:parent.width
                            Readback{text:parent.modelData.name+" "+root.draft[parent.modelData.key]}
                            SelectorSlider{objectName:"soulStamp_"+parent.modelData.key;width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:parent.modelData.lo;maximumValue:parent.modelData.hi;valueStep:1;currentValue:root.draft[parent.modelData.key];onValueRequested:value=>root.draft[parent.modelData.key]=Math.round(value)}
                        }
                    }
                    ModeButton{objectName:"soulStampFollowPath";visible:!root.slidersOnly&&root.key==="1:5";width:parent.width;height:22;textOnly:true;labelText:"Follow path";selected:root.draft.stampFollowPath;onTriggered:root.draft.stampFollowPath=!root.draft.stampFollowPath}
                    Readback{visible:!root.slidersOnly&&root.key==="3:1";text:"Figure form"}
                    SoulCanvasCombo{objectName:"soulFigureMode";width:parent.width;height:22;minimumPopupWidth:110;font.pixelSize:9;visible:!root.slidersOnly&&root.key==="3:1";model:root.draft.figureModes.map(v=>v.label);currentIndex:root.draft.figureModes.findIndex(v=>v.id===root.draft.figureMode);onActivated:index=>root.draft.setFigureMode(root.draft.figureModes[index].id)}
                    ModeButton{objectName:"soulFigureAngleLock";visible:!root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="line";width:parent.width;height:22;textOnly:true;labelText:"Angle "+root.measurements.selectedAngle+"°";selected:root.measurements.angleLock;onTriggered:root.measurements.angleLock=!root.measurements.angleLock}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="polygon";text:"Sides "+root.draft.figureSides}
                    SelectorSlider{objectName:"soulFigureSides";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="polygon";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:3;maximumValue:64;valueStep:1;currentValue:root.draft.figureSides;onValueRequested:value=>root.draft.figureSides=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="star";text:"Points "+root.draft.figureStarPoints}
                    SelectorSlider{objectName:"soulFigureStarPoints";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="star";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:3;maximumValue:32;valueStep:1;currentValue:root.draft.figureStarPoints;onValueRequested:value=>root.draft.figureStarPoints=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="star";text:"Inner "+root.draft.figureInner+"%"}
                    SelectorSlider{objectName:"soulFigureInner";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="star";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:10;maximumValue:95;valueStep:1;currentValue:root.draft.figureInner;onValueRequested:value=>root.draft.figureInner=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&["curve","bezier"].includes(root.draft.figureMode);text:"Bend "+root.draft.figureBendA}
                    SelectorSlider{objectName:"soulFigureBendA";visible:root.slidersOnly&&root.key==="3:1"&&["curve","bezier"].includes(root.draft.figureMode);width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:-100;maximumValue:100;valueStep:1;currentValue:root.draft.figureBendA;onValueRequested:value=>root.draft.figureBendA=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="bezier";text:"Bend 2 "+root.draft.figureBendB}
                    SelectorSlider{objectName:"soulFigureBendB";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureMode==="bezier";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:-100;maximumValue:100;valueStep:1;currentValue:root.draft.figureBendB;onValueRequested:value=>root.draft.figureBendB=Math.round(value)}
                    ModeButton{objectName:"soulFigureFill";visible:!root.slidersOnly&&root.key==="3:1"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);width:parent.width;height:22;textOnly:true;labelText:"Fill";selected:root.draft.figureFill;onTriggered:root.draft.figureFill=!root.draft.figureFill}
                    SoulCanvasCombo{objectName:"soulFigureFillKind";width:parent.width;height:22;visible:!root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);model:["Solid","Gradient","Pattern"];currentIndex:["solid","gradient","pattern"].indexOf(root.draft.figureFillKind);onActivated:index=>root.draft.figureFillKind=["solid","gradient","pattern"][index]}
                    SoulCanvasCombo{objectName:"soulFigureFillPattern";width:parent.width;height:22;visible:!root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&root.draft.figureFillKind==="pattern"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);model:["Stripes","Checker"];currentIndex:["stripe","checker"].indexOf(root.draft.figureFillPattern);onActivated:index=>root.draft.figureFillPattern=["stripe","checker"][index]}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&root.draft.figureFillKind!=="solid"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);text:"Fill angle "+root.draft.figureFillAngle+"°"}
                    SelectorSlider{objectName:"soulFigureFillAngle";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&root.draft.figureFillKind!=="solid"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;minimumValue:0;maximumValue:359;valueStep:1;currentValue:root.draft.figureFillAngle;onValueRequested:value=>root.draft.figureFillAngle=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&root.draft.figureFillKind==="pattern"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);text:"Fill cell "+root.draft.figureFillCell+" px"}
                    SelectorSlider{objectName:"soulFigureFillCell";visible:root.slidersOnly&&root.key==="3:1"&&root.draft.figureFill&&root.draft.figureFillKind==="pattern"&&["rectangle","ellipse","polygon","star"].includes(root.draft.figureMode);width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;minimumValue:4;maximumValue:1024;valueStep:1;currentValue:root.draft.figureFillCell;onValueRequested:value=>root.draft.figureFillCell=Math.round(value)}

                    Readback{visible:root.slidersOnly&&root.key==="1:2";text:"Hardness · "+root.draft.brushHardnessLabels[root.draft.brushHardness]}
                    Grid{objectName:"soulBrushHardnessDetents";visible:root.slidersOnly&&root.key==="1:2";width:parent.width;columns:Math.max(1,Math.min(5,Math.floor((width+2)/22)));spacing:2
                        Repeater{model:5;ModeButton{required property int index;objectName:"soulBrushHardness_"+index;width:Math.max(0,(parent.width-(parent.columns-1)*parent.spacing)/parent.columns);height:22;textOnly:true;labelText:String(index+1);selected:root.draft.brushHardness===index;Accessible.name:root.draft.brushHardnessLabels[index];onTriggered:root.draft.setBrushHardness(index)}}
                    }
                    Readback{visible:root.slidersOnly&&root.key==="1:2";text:"Density "+root.draft.brushDensity+"%"}
                    SelectorSlider{objectName:"soulBrushDensity";visible:root.slidersOnly&&root.key==="1:2";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.draft.brushDensity;onValueRequested:value=>root.draft.setBrushDensity(Math.round(value))}
                    Readback{visible:root.slidersOnly&&root.ink;text:"Width "+root.draft.activeStroke.thickness+"px"}
                    SelectorSlider{objectName:"soulToolGroupThickness";visible:root.slidersOnly&&root.ink;width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:root.key==="pixel"?1:0;maximumValue:root.draft.brushSizeMaximum(root.key);valueStep:root.draft.brushSizeStep(root.key);currentValue:root.draft.activeStroke.thickness;onValueRequested:value=>root.draft.setStroke(root.key,"thickness",Math.round(value/valueStep)*valueStep)}
                    Readback{
                        objectName:"soulToolGroupOpacityReadback"
                        visible:root.slidersOnly;text:"Opacity "+root.draft.activeStroke.opacity+"%"
                        WheelHandler{
                            target:null;blocking:true;enabled:root.key==="2:3"&&!toolOpacity.stepGestureActive&&!root.doc.pendingGradient
                            onWheel:event=>{
                                const delta=event.angleDelta.y||event.pixelDelta.y;
                                if(delta)root.draft.setStroke(root.key,"opacity",Math.max(toolOpacity.minimumValue,Math.min(toolOpacity.maximumValue,toolOpacity.currentValue+(delta>0?toolOpacity.valueStep:-toolOpacity.valueStep))));
                                event.accepted=!!delta;
                            }
                        }
                    }
                    SelectorSlider{id:toolOpacity;visible:root.slidersOnly;objectName:"soulToolGroupOpacity";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.draft.activeStroke.opacity;onValueRequested:value=>root.draft.setStroke(root.key,"opacity",Math.round(value))}
                }
            }
            Row{visible:!root.slidersOnly&&!!root.artworkViewport&&(root.key==="3:0"||root.region);width:parent.width;spacing:2
                ModeButton{visible:!root.slidersOnly;objectName:"soulSelectionCopy";width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Copy";enabled:!!root.doc.activeRegion?.pixels;onTriggered:root.artworkViewport.copySelection()}
                ModeButton{visible:!root.slidersOnly;objectName:"soulSelectionCut";width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Cut";enabled:!!root.doc.activeRegion?.pixels;onTriggered:root.artworkViewport.cutSelection()}
                ModeButton{visible:!root.slidersOnly;objectName:"soulSelectionPaste";width:(parent.width-4)/3;height:22;textOnly:true;labelText:"Paste";enabled:!!root.doc.selectionClipboard;onTriggered:root.artworkViewport.pasteSelection()}
            }
            ModeButton{objectName:"soulDeleteOutsideSelection";visible:!root.slidersOnly&&!!root.artworkViewport&&!!root.doc.activeRegion&&!root.doc.transformActive;width:parent.width;height:22;textOnly:true;labelText:"Delete outside selection";onTriggered:root.artworkViewport.deleteOutsideSelection()}
            Loader{
                width:parent.width;active:root.key==="3:2"
                sourceComponent:SoulTextToolPane{width:body.width;layoutDraft:root.draft;doc:root.doc;kind:"text";slidersOnly:root.slidersOnly}
            }
            Loader{
                width:parent.width;active:root.key==="3:3"
                sourceComponent:SoulTextToolPane{width:body.width;layoutDraft:root.draft;doc:root.doc;kind:"bubble";slidersOnly:root.slidersOnly}
            }
            Loader{
                width:parent.width;active:root.key==="3:4"||root.key==="3:5"
                sourceComponent:Column{
                    width:body.width;spacing:2
                    Readback{visible:!root.slidersOnly&&root.key==="3:4";objectName:"soulProtractorStep";text:["Pick vertex","Pick first ray","Pick second ray","Angle complete"][root.measurement?.length??0]}
                    Readback{visible:!root.slidersOnly&&root.key==="3:4";objectName:"soulProtractorDegrees";text:root.measurement?.length===3?root.measurements.angleBetween(root.measurement).toFixed(2)+"°":"—°";color:Colors.yellow}
                    Readback{visible:!root.slidersOnly&&root.key==="3:4"&&(root.measurement?.length??0)>=2;text:(root.measurement?.length??0)>=2?"Ray A "+root.measurements.distance(root.measurement[0],root.measurement[1]).toFixed(2)+"px":""}
                    Readback{visible:!root.slidersOnly&&root.key==="3:4"&&(root.measurement?.length??0)>=3;text:(root.measurement?.length??0)>=3?"Ray B "+root.measurements.distance(root.measurement[0],root.measurement[2]).toFixed(2)+"px":""}
                    Readback{visible:!root.slidersOnly&&root.key==="3:5";text:"Drag to pick direction"}
                    Readback{visible:root.key==="3:5";objectName:"soulAngleReadback";text:root.measurements.selectedAngle+"°";color:Colors.yellow}
                    SelectorSlider{objectName:"soulAngleSelectorSlider";visible:root.slidersOnly&&root.key==="3:5";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:0;maximumValue:359;valueStep:1;currentValue:root.measurements.selectedAngle;onValueRequested:value=>root.measurements.setAngle(value,root.doc.selectedId)}
                    Readback{visible:!root.slidersOnly&&root.key==="3:5";text:"Snap "+root.measurements.snapStep+"°"}
                    Row{visible:!root.slidersOnly&&root.key==="3:5";width:parent.width;spacing:2
                        ModeButton{visible:!root.slidersOnly;objectName:"soulAngleSnapPrevious";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"−";enabled:root.measurements.snapSteps.indexOf(root.measurements.snapStep)>0;onTriggered:root.measurements.setSnap(root.measurements.snapSteps[root.measurements.snapSteps.indexOf(root.measurements.snapStep)-1])}
                        ModeButton{visible:!root.slidersOnly;objectName:"soulAngleSnapNext";width:(parent.width-2)/2;height:22;textOnly:true;labelText:"+";enabled:root.measurements.snapSteps.indexOf(root.measurements.snapStep)<root.measurements.snapSteps.length-1;onTriggered:root.measurements.setSnap(root.measurements.snapSteps[root.measurements.snapSteps.indexOf(root.measurements.snapStep)+1])}
                    }
                    ModeButton{objectName:"soulAngleLock";visible:!root.slidersOnly&&root.key==="3:5";width:parent.width;height:22;textOnly:true;labelText:"Lock Figure line";selected:root.measurements.angleLock;onTriggered:root.measurements.angleLock=!root.measurements.angleLock}
                    ModeButton{visible:!root.slidersOnly;objectName:"soulMeasurementClear";width:parent.width;height:22;textOnly:true;labelText:"Clear";onTriggered:root.measurements.clear(root.doc.selectedId,root.key==="3:4"?"protractor":"angle")}
                }
            }
            Loader{
                width:parent.width;active:root.region&&!!root.doc
                sourceComponent:Column{
                    width:body.width;spacing:2
                    Readback{visible:root.slidersOnly&&root.wand;text:"Tolerance "+root.doc.wandTolerance}
                    SelectorSlider{objectName:"soulWandTolerance";visible:root.slidersOnly&&root.wand;width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:0;maximumValue:255;valueStep:1;currentValue:root.doc.wandTolerance;onValueRequested:value=>root.doc.wandTolerance=Math.round(value)}
                    Choice{objectName:"soulRegionContiguous";visible:!root.slidersOnly&&root.key==="2:1";model:["Contiguous","Global"];currentIndex:root.doc.regionContiguous?0:1;onActivated:index=>root.doc.regionContiguous=index===0}
                    Choice{objectName:"soulRegionSampleMode";visible:!root.slidersOnly&&root.wand;model:["Active layer","Visible artwork","Reference layers"];currentIndex:["active","visible","reference"].indexOf(root.doc.regionSourceMode);onActivated:index=>root.doc.setRegionSampleMode(["active","visible","reference"][index])}
                    Readback{visible:!root.slidersOnly&&root.key==="2:4";text:"Selection shape"}
                    Choice{objectName:"soulSelectionShapeMode";visible:!root.slidersOnly&&root.key==="2:4";model:root.draft.selectionShapeModes.map(v=>v.label);currentIndex:root.draft.selectionShapeModes.findIndex(v=>v.id===root.draft.selectionShapeMode);onActivated:index=>root.draft.setSelectionShapeMode(root.draft.selectionShapeModes[index].id)}
                    Readback{visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="polygon";text:"Sides "+root.draft.selectionShapeSides}
                    SelectorSlider{objectName:"soulSelectionShapeSides";visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="polygon";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:3;maximumValue:64;valueStep:1;currentValue:root.draft.selectionShapeSides;onValueRequested:value=>root.draft.selectionShapeSides=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="star";text:"Points "+root.draft.selectionShapeStarPoints}
                    SelectorSlider{objectName:"soulSelectionShapeStarPoints";visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="star";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:3;maximumValue:32;valueStep:1;currentValue:root.draft.selectionShapeStarPoints;onValueRequested:value=>root.draft.selectionShapeStarPoints=Math.round(value)}
                    Readback{visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="star";text:"Inner "+root.draft.selectionShapeInner+"%"}
                    SelectorSlider{objectName:"soulSelectionShapeInner";visible:root.slidersOnly&&root.key==="2:4"&&root.draft.selectionShapeMode==="star";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;minimumValue:10;maximumValue:95;valueStep:1;currentValue:root.draft.selectionShapeInner;onValueRequested:value=>root.draft.selectionShapeInner=Math.round(value)}
                    Choice{objectName:"soulRegionOperation";visible:!root.slidersOnly&&["2:0","2:1","2:4"].includes(root.key);model:["Replace","Add","Subtract","Intersect"];currentIndex:["replace","add","subtract","intersect"].indexOf(root.doc.regionOperation);onActivated:index=>root.doc.regionOperation=["replace","add","subtract","intersect"][index]}
                    Readback{visible:!root.slidersOnly&&["2:0","2:4"].includes(root.key);text:"Shift add · Alt subtract · Shift+Alt intersect"}
                    Readback{visible:!root.slidersOnly;text:(root.doc.activeRegion?.pixels??0)+" px selected"}
                    ModeButton{visible:!root.slidersOnly;objectName:"soulClearRegion";width:parent.width;height:22;labelText:"Clear";textOnly:true;labelFontSize:9;onTriggered:root.doc.clearRegion()}
                }
            }
        }
    }
    NeonScrollBar{flickable:root.scroll?viewport:null;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
}
