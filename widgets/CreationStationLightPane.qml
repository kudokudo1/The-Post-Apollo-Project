import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief
import "CreationStationTextureRecipe.js" as Texture

Item {
    id: pane
    objectName:"creationStationLightPane"
    required property var draft
    required property var materialDraft
    required property var canvasDraft
    readonly property var specimenLayer:draft.specimenId==="alloy"?Texture.preset("aluminum",materialDraft?.originalLayer()).layers[0]:materialDraft?.selectedResolvedLayer
    readonly property bool supported:!!specimenLayer&&Relief.lightSupports(specimenLayer.pattern)
    Flickable {
        id:work
        anchors.fill:parent;anchors.rightMargin:rail.reservedExtent+3
        contentWidth:Math.max(520,width);contentHeight:Math.max(height,420,controls.implicitHeight+16)
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.AutoFlickDirection
        Row {
            width:work.contentWidth;height:work.contentHeight;spacing:8
            SectionFrame {
                width:(parent.width-parent.spacing)*.55;height:parent.height;inset:6
                fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                Row {
                    id:sourceRail
                    anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:24;spacing:3
                    Repeater {
                        model:[{id:"material",label:"Selected Material"},{id:"alloy",label:"PX Alloy"}]
                        ModeButton {
                            required property var modelData
                            width:(sourceRail.width-3)/2;height:24;textOnly:true;bordered:false
                            labelText:modelData.label;labelFontSize:10
                            objectName:"creationStationLightSpecimen_"+modelData.id
                            selected:pane.draft.specimenId===modelData.id;onTriggered:pane.draft.setSpecimen(modelData.id)
                        }
                    }
                }
                Row {
                    id:targetRail
                    anchors.top:sourceRail.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right;height:24;spacing:3
                    Repeater {
                        model:[{id:"",label:"Swatch"},{id:"shape",label:"Shape"},{id:"form",label:"Form"}]
                        ModeButton {
                            required property var modelData
                            width:(targetRail.width-6)/3;height:24;textOnly:true;bordered:false
                            labelText:modelData.label;labelFontSize:10
                            objectName:"creationStationLightTarget_"+(modelData.id||"swatch")
                            selected:pane.draft.target===modelData.id;onTriggered:pane.draft.setTarget(modelData.id)
                        }
                    }
                }
                Loader {
                    id:specimen
                    anchors.top:targetRail.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right
                    anchors.bottom:notice.top;anchors.bottomMargin:5
                    active:pane.supported
                    sourceComponent:CreationStationMaterialRelief {
                        objectName:"creationStationLightSpecimen"
                        parameters:pane.specimenLayer
                        settings:pane.materialDraft?.reliefSettings??Relief.defaults
                        canvasDraft:pane.canvasDraft;target:pane.draft.target
                        lightSource:pane.draft.recipe
                    }
                }
                GohuText {
                    id:notice
                    anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;height:35
                    wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.cyan
                    text:pane.supported?"ACTUAL MATERIAL NORMALS // LOCAL "+pane.draft.recipe.kind.toUpperCase()+" ILLUMINATION"
                        :"SELECTED MATERIAL HAS NO LIGHT STUDY // CHOOSE PX ALLOY"
                }
            }
            SectionFrame {
                width:parent.width-parent.spacing-parent.children[0].width;height:parent.height;inset:6
                fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
                Column {
                    id:controls
                    width:parent.width;spacing:4
                    GohuText {width:parent.width;text:"LIGHT // SOURCE, NOT EMISSION";color:Colors.white;font.pixelSize:10}
                    Row {
                        width:parent.width;height:24;spacing:3
                        Repeater {
                            model:["directional","point"]
                            ModeButton {
                                required property string modelData
                                objectName:"creationStationLightKind_"+modelData
                                width:(parent.width-3)/2;height:24;textOnly:true;bordered:false
                                labelText:modelData==="point"?"Point":"Directional";labelFontSize:10
                                selected:pane.draft.recipe.kind===modelData
                                onTriggered:pane.draft.setParameter("kind",modelData)
                            }
                        }
                    }
                    Flow {
                        width:parent.width;spacing:3
                        Repeater {
                            model:pane.draft.paletteDraft?.swatchNames||[]
                            CreationStationSwatchButton {
                                required property string modelData
                                objectName:"creationStationLightColor_"+modelData
                                width:Math.max(27,(controls.width-15)/6);height:22
                                swatchInk:pane.draft.paletteDraft.colorFor(modelData);accentColor:swatchInk
                                selected:String(swatchInk).toUpperCase()===pane.draft.recipe.color
                                acceptedButtons:Qt.LeftButton
                                onLeftClicked:pane.draft.chooseColor(modelData)
                                CreationStationColorSwatch {anchors.fill:parent;anchors.margins:2;ink:parent.swatchInk;maximumGlyphSize:15}
                            }
                        }
                    }
                    GohuText {width:parent.width;text:"LIGHT COLOR // "+pane.draft.recipe.color;color:Colors.cyan;font.pixelSize:10}
                    Repeater {
                        model:[{key:"azimuth",label:"Angle",min:0,max:359,unit:"°"},{key:"elevation",label:"Elevation",min:10,max:85,unit:"°"},
                            {key:"intensity",label:"Intensity",min:0,max:200,unit:"%"},{key:"distance",label:"Distance",min:40,max:400,unit:"%"}]
                        Item {
                            id:r
                            required property var modelData
                            width:parent.width;height:visible?26:0;visible:modelData.key!=="distance"||pane.draft.recipe.kind==="point"
                            GohuText {width:65;height:parent.height;text:r.modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                            SelectorSlider {
                                objectName:"creationStationLightSlider_"+r.modelData.key
                                x:67;width:Math.max(1,parent.width-115);height:parent.height
                                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                                minimumValue:r.modelData.min;maximumValue:r.modelData.max
                                valueStep:1;currentValue:pane.draft.recipe[r.modelData.key];showIndexReadout:false
                                responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                                onValueRequested:v=>pane.draft.setParameter(r.modelData.key,v)
                            }
                            GohuText {anchors.right:parent.right;width:43;height:parent.height;font.pixelSize:10;color:Colors.cyan
                                text:pane.draft.recipe[r.modelData.key]+r.modelData.unit;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter}
                        }
                    }
                    ModeButton {resetArtwork:true;
                        objectName:"creationStationLightReset";width:parent.width;height:24;textOnly:true;bordered:false
                        labelText:"Reset Light";labelFontSize:10;onTriggered:pane.draft.reset()
                    }
                    GohuText {
                        width:parent.width;height:60;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:10
                        text:"LIGHT illuminates geometric surfaces. GLOW is emission. BLOOM spreads bright imagery; BLUR filters imagery. Light study only // no assigned event or live Apply."
                    }
                }
            }
        }
    }
    NeonScrollBar {id:rail;flickable:work;geometryMode:"viewport";orientation:Qt.Vertical;mountingParent:pane;x:work.width+3;y:0;height:work.height}
}

