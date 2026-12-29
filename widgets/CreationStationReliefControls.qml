import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief

Column {
    id: controls
    required property var draft
    spacing:3
    GohuText {
        width:parent.width
        text:"RELIEF // SELECTED LAYER; INSPECTION ONLY"
        color:Colors.white;font.pixelSize:10
    }
    Repeater {
        model:[{id:"height",label:"Height",unit:"%"},{id:"tilt",label:"Tilt",unit:"°"},
            {id:"lightAngle",label:"Light Dir",unit:"°"},{id:"lightElevation",label:"Light Elev",unit:"°"},
            {id:"gloss",label:"Gloss",unit:"%"}]
        Item {
            id:row
            required property var modelData
            readonly property int value:controls.draft.reliefSettings[modelData.id]
            width:parent.width;height:24
            GohuText {
                width:60;height:parent.height;text:row.modelData.label
                color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationReliefSlider_"+row.modelData.id
                x:64;width:Math.max(1,parent.width-112);height:parent.height
                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                minimumValue:Relief.limits[row.modelData.id][0];maximumValue:Relief.limits[row.modelData.id][1]
                valueStep:1;currentValue:row.value;showIndexReadout:false
                responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                Accessible.name:row.modelData.label+" 3D specimen parameter"
                onValueRequested:value=>controls.draft.setReliefParameter(row.modelData.id,value)
            }
            GohuText {
                objectName:"creationStationReliefReadout_"+row.modelData.id
                anchors.right:parent.right;width:44;height:parent.height
                text:(row.modelData.id==="height"&&row.value>0?"+":"")+row.value+row.modelData.unit
                color:Colors.cyan;font.pixelSize:10
                horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
            }
        }
    }
    Column {
        width:parent.width;spacing:3
        visible:controls.draft.pattern==="waves"
        GohuText {
            width:parent.width
            text:"WATER // MOVING 3D SURFACE"
            color:Colors.white;font.pixelSize:10
        }
        Row {
            width:parent.width;height:24;spacing:4
            ModeButton {
                objectName:"creationStationWaterStatic"
                width:(parent.width-4)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10
                labelText:"Static"
                selected:!controls.draft.waterMotionEnabled
                Accessible.name:"Static water relief"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:controls.draft.setWaterMode(false)
                Keys.onSpacePressed:controls.draft.setWaterMode(false)
                onTriggered:controls.draft.setWaterMode(false)
            }
            ModeButton {
                objectName:"creationStationWaterPlay"
                width:(parent.width-4)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10
                labelText:controls.draft.waterPlaying?"Pause Flow":"Play Flow"
                selected:controls.draft.waterMotionEnabled
                Accessible.name:labelText+" animated water surface"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:controls.draft.toggleWaterPlaying()
                Keys.onSpacePressed:controls.draft.toggleWaterPlaying()
                onTriggered:controls.draft.toggleWaterPlaying()
            }
        }
        Repeater {
            model:[{id:"speed",label:"Speed"},{id:"amplitude",label:"Amplitude"},{id:"flow",label:"Flow"}]
            Item {
                id:motionRow
                required property var modelData
                readonly property int value:controls.draft.waterSettings[modelData.id]
                width:parent.width;height:24
                GohuText {
                    width:60;height:parent.height;text:motionRow.modelData.label
                    color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
                }
                SelectorSlider {
                    objectName:"creationStationWaterSlider_"+motionRow.modelData.id
                    x:64;width:Math.max(1,parent.width-112);height:parent.height
                    selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                    minimumValue:Relief.waterLimits[motionRow.modelData.id][0]
                    maximumValue:Relief.waterLimits[motionRow.modelData.id][1]
                    valueStep:1;currentValue:motionRow.value;showIndexReadout:false
                    responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                    Accessible.name:motionRow.modelData.label+" moving water parameter"
                    onValueRequested:value=>controls.draft.setWaterParameter(motionRow.modelData.id,value)
                }
                GohuText {
                    anchors.right:parent.right;width:44;height:parent.height
                    text:motionRow.value+"%";color:Colors.cyan;font.pixelSize:10
                    horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                }
            }
        }
        GohuText {
            width:parent.width;wrapMode:Text.WordWrap
            text:controls.draft.waterMotionEnabled
                ?(controls.draft.waterPlaying?(controls.draft.reliefSettings.height===0||controls.draft.waterSettings.amplitude===0||controls.draft.density===0||controls.draft.strength===0?"Flow ready // no visible relief.":"Flow active when visible."):"Flow suspended at the current surface.")
                :"Play Flow to animate the 3D surface."
            color:Colors.cyan;font.pixelSize:9
        }
    }
    GohuText {
        width:parent.width;wrapMode:Text.WordWrap
        text:"Height: negative = recess (fibers become grooves), zero = flat, positive = raised. Gloss is a local highlight, not refraction or transmission."
        color:Colors.white;font.pixelSize:9
    }
}
