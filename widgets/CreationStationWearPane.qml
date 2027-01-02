import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationWearPane"
    required property var draft
    property string eventId:""
    // Shared FX event rail is navigation only; wear is local interactive
    // stimulus, not an assigned open/close/move/resize animation.
    Row {
        anchors.fill:parent;spacing:10
        SectionFrame {
            id:preview;objectName:"creationStationWearPreview"
            width:Math.floor((parent.width-parent.spacing)*.56);height:parent.height;inset:6
            fillColor:Colors.black;fillOpacity:.45;borderColor:Colors.white;borderWidth:1
            GohuText {
                id:title;anchors.top:parent.top;anchors.left:parent.left;anchors.right:wearHistory.left;anchors.rightMargin:3
                height:wearHistory.height;verticalAlignment:Text.AlignVCenter
                text:"WEAR SPECIMEN // "+pane.draft.selectedMaterial.toUpperCase()
                font.pixelSize:10;color:Colors.white;elide:Text.ElideRight
            }
            CreationStationEditorHistoryButtons {
                id:wearHistory;owner:pane.draft;namePrefix:"creationStationWearHistory"
                anchors.top:parent.top;anchors.right:parent.right;height:20
            }
            CreationStationWearSpecimen {
                anchors.top:title.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right
                anchors.bottom:readout.top;anchors.bottomMargin:5;draft:pane.draft
            }
            GohuText {
                id:readout;objectName:"creationStationWearReadout"
                anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                text:"LOCAL CELLS "+pane.draft.affectedCells+" / 384  •  PEAK "+Math.round(pane.draft.peakWear*100)+"%"
                font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight
            }
        }
        Item {
            width:parent.width-preview.width-parent.spacing;height:parent.height
            Flickable {
                id:controls;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+3
                contentWidth:width;contentHeight:rows.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
                Column {
                    id:rows;width:controls.width;spacing:5
                    Row {
                        width:parent.width;height:26;spacing:4
                        Repeater {
                            model:[{id:"plastic",label:"Plastic"},{id:"fur",label:"Fur"}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationWearMaterial_"+modelData.id
                                width:(rows.width-4)/2;height:parent.height;textOnly:true;labelFontSize:10
                                labelText:modelData.label;selected:pane.draft.selectedMaterial===modelData.id
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Accessible.name:modelData.label+" wear material"
                                Keys.onReturnPressed:pane.draft.selectMaterial(modelData.id)
                                Keys.onSpacePressed:pane.draft.selectMaterial(modelData.id)
                                onTriggered:pane.draft.selectMaterial(modelData.id)
                            }
                        }
                    }
                    Row {
                        width:parent.width;height:25;spacing:4;visible:pane.draft.selectedMaterial==="plastic"
                        Repeater {
                            model:[{id:"lighten",label:"Lighten"},{id:"darken",label:"Darken"}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationWearResponse_"+modelData.id
                                width:(rows.width-4)/2;height:parent.height;textOnly:true;labelFontSize:10
                                labelText:modelData.label;selected:pane.draft.recipe.response===modelData.id
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Accessible.name:modelData.label+" plastic wear"
                                Keys.onReturnPressed:pane.draft.setParameter("response",modelData.id)
                                Keys.onSpacePressed:pane.draft.setParameter("response",modelData.id)
                                onTriggered:pane.draft.setParameter("response",modelData.id)
                            }
                        }
                    }
                    Repeater {
                        model:[{id:"strength",label:"Strength",min:0,max:100},{id:"rate",label:"Rate",min:1,max:100},
                            {id:"radius",label:"Radius",min:1,max:5},{id:"recovery",label:"Recovery",min:0,max:100}]
                        Item {
                            required property var modelData;width:rows.width;height:25
                            GohuText {width:64;height:parent.height;text:modelData.label;font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
                            SelectorSlider {
                                objectName:"creationStationWearControl_"+modelData.id
                                x:65;width:Math.max(1,parent.width-102);height:parent.height
                                horizontalLayout:true;selectorProfile:"step";minimumValue:modelData.min;maximumValue:modelData.max
                                valueStep:1;currentValue:pane.draft.recipe[modelData.id];accentColor:Colors.cyan
                                onValueRequested:value=>pane.draft.setParameter(modelData.id,Math.round(value))
                            }
                            GohuText {anchors.right:parent.right;width:36;height:parent.height;text:String(pane.draft.recipe[modelData.id]);color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
                        }
                    }
                    Row {
                        width:rows.width;height:25;spacing:3
                        Repeater {
                            model:[{id:"sample",label:"Rub sample"},{id:"recover",label:"Recover"},{id:"reset",label:"Reset wear"},{id:"defaults",label:"Recipe reset"}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationWearAction_"+modelData.id
                                resetArtwork:modelData.id==="reset"||modelData.id==="defaults"
                                width:(rows.width-9)/4;height:parent.height;textOnly:true;labelText:modelData.label;labelFontSize:9
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Accessible.name:modelData.label
                                Keys.onReturnPressed:perform()
                                Keys.onSpacePressed:perform()
                                onTriggered:perform()
                                function perform(){
                                    if(modelData.id==="sample")pane.draft.sampleWear();
                                    else if(modelData.id==="recover")pane.draft.recoverOnce();
                                    else if(modelData.id==="reset")pane.draft.resetWear();
                                    else pane.draft.resetRecipe();
                                }
                            }
                        }
                    }
                    ModeButton {
                        objectName:"creationStationWearSimulationToggle"
                        width:rows.width;height:24;textOnly:true
                        labelText:pane.draft.simulationActive?"TIME STUDY // ON":"TIME STUDY // OFF"
                        selected:pane.draft.simulationActive
                        onTriggered:pane.draft.setSimulation(!pane.draft.simulationActive)
                    }
                    Row {
                        width:rows.width;height:25;spacing:3;visible:pane.draft.simulationActive
                        GohuText {width:70;height:parent.height;text:"Exposure";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                        SelectorSlider {
                            objectName:"creationStationWearExposureSteps"
                            width:Math.max(1,parent.width-110);height:parent.height
                            selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:30;valueStep:1
                            currentValue:pane.draft.exposureSteps;accentColor:Colors.cyan
                            onValueRequested:v=>pane.draft.setExposureSteps(Math.round(v))
                        }
                        GohuText {width:34;height:parent.height;text:pane.draft.exposureSteps;color:Colors.cyan;font.pixelSize:10}
                    }
                    Row {
                        width:rows.width;height:25;spacing:3;visible:pane.draft.simulationActive
                        GohuText {width:70;height:parent.height;text:"Time steps";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                        SelectorSlider {
                            objectName:"creationStationWearSimulationTime"
                            width:Math.max(1,parent.width-110);height:parent.height
                            selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:60;valueStep:1
                            currentValue:pane.draft.simulationStep;accentColor:Colors.cyan
                            onValueRequested:v=>pane.draft.scrubSimulation(Math.round(v))
                        }
                        GohuText {width:34;height:parent.height;text:pane.draft.simulationStep;color:Colors.cyan;font.pixelSize:10}
                    }
                    GohuText {
                        width:rows.width;visible:pane.draft.simulationActive;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.cyan
                        text:"SIMULATED "+(pane.draft.simulationStep<=pane.draft.exposureSteps?"EXPOSURE":"RECOVERY")+" // scrub only, manual specimen retained."
                    }
                    GohuText {
                        width:rows.width;wrapMode:Text.Wrap;textFormat:Text.PlainText;font.pixelSize:10;color:Colors.white
                        text:pane.draft.selectedMaterial==="plastic"?"Press / rub to locally scratch and alter the existing plastic. Repeat to deepen.":"Press / rub to remove and shorten local procedural fibers. Repeat to thin."
                    }
                    GohuText {
                        width:rows.width;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.cyan
                        text:"PREVIEW ONLY • recipe ≠ accumulated wear • Recover is a deliberate step. Not assigned to event "+pane.eventId.toUpperCase()+"; no desktop tracking; not captured in Look or Loadout."
                    }
                }
            }
            NeonScrollBar {id:bar;flickable:controls;geometryMode:"viewport";anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom;visible:scrollable}
        }
    }
}
