import QtQuick
import "../components"
import "CreationStationMaterialRelief.js" as Relief

Column {
        id:controls
        required property var draft
        property bool optical:false
        property bool bodyAvailable:true
        readonly property bool moving:optical?draft.causticMotionEnabled:draft.waterMotionEnabled
        readonly property bool playing:optical?draft.causticPlaying:draft.waterPlaying
        readonly property var settings:optical?draft.causticSettings:draft.waterSettings
        function setMode(enabled){return optical?draft.setCausticMode(enabled):draft.setWaterMode(enabled)}
        function toggle(){return optical?draft.toggleCausticPlaying():draft.toggleWaterPlaying()}
        function setParameter(key,value){return optical?draft.setCausticParameter(key,value):draft.setWaterParameter(key,value)}
        spacing:3
        GohuText {
            width:parent.width
            text:controls.optical?"SHALLOW WATER // CAUSTIC LIGHT":"WATER // MOVING 3D SURFACE"
            color:Colors.white;font.pixelSize:10
        }
        Row {
            id:geometryModes
            visible:!controls.optical
            width:parent.width;height:visible?24:0;spacing:4
            Repeater {
                model:[{id:"surface",label:"Surface"},{id:"body",label:"Liquid Body"}]
                ModeButton {
                    required property var modelData
                    objectName:"creationStationWaterGeometry_"+modelData.id
                    width:(geometryModes.width-4)/2;height:geometryModes.height
                    textOnly:true;bordered:false;labelFontSize:10;labelText:modelData.label
                    selected:(controls.bodyAvailable?controls.draft.waterGeometry:"surface")===modelData.id
                    enabled:controls.bodyAvailable
                    Accessible.name:modelData.label+" geometric water specimen"
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    function choose(){if(enabled)controls.draft.setWaterGeometry(modelData.id)}
                    Keys.onReturnPressed:choose()
                    Keys.onSpacePressed:choose()
                    onTriggered:choose()
                }
            }
        }
        GohuText {
            width:parent.width
            visible:!controls.optical
            height:visible?20:0;wrapMode:Text.WordWrap
            text:!controls.bodyAvailable?"Shape/Form inspect the surface. Body choice is retained for the swatch."
                :controls.draft.waterGeometry==="body"?"Closed deforming geometry and actual droplets; not physical fluid/refraction."
                :"Continuous moving surface."
            color:Colors.cyan;font.pixelSize:8
        }
        Row {
            width:parent.width;height:24;spacing:4
            ModeButton {
                objectName:controls.optical?"creationStationCausticStatic":"creationStationWaterStatic"
                width:(parent.width-4)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10
                labelText:"Static"
                selected:!controls.moving
                Accessible.name:controls.optical?"Static caustic light":"Static water relief"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:controls.setMode(false)
                Keys.onSpacePressed:controls.setMode(false)
                onTriggered:controls.setMode(false)
            }
            ModeButton {
                objectName:controls.optical?"creationStationCausticPlay":"creationStationWaterPlay"
                width:(parent.width-4)/2;height:parent.height
                textOnly:true;bordered:false;labelFontSize:10
                labelText:controls.playing?"Pause Flow":"Play Flow"
                selected:controls.moving
                Accessible.name:labelText+" animated water surface"
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Keys.onReturnPressed:controls.toggle()
                Keys.onSpacePressed:controls.toggle()
                onTriggered:controls.toggle()
            }
        }
        Repeater {
            model:[{id:"speed",label:"Speed"},{id:"amplitude",label:"Amplitude"},{id:"flow",label:"Flow"}]
            Item {
                id:motionRow
                required property var modelData
                readonly property int value:controls.settings[modelData.id]
                width:parent.width;height:24
                GohuText {
                    width:60;height:parent.height;text:motionRow.modelData.label
                    color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter
                }
                SelectorSlider {
                    objectName:(controls.optical?"creationStationCausticSlider_":"creationStationWaterSlider_")+motionRow.modelData.id
                    x:64;width:Math.max(1,parent.width-112);height:parent.height
                    selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                    minimumValue:Relief.waterLimits[motionRow.modelData.id][0]
                    maximumValue:Relief.waterLimits[motionRow.modelData.id][1]
                    valueStep:1;currentValue:motionRow.value;showIndexReadout:false
                    responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                    Accessible.name:motionRow.modelData.label+" moving water parameter"
                    onValueRequested:value=>controls.setParameter(motionRow.modelData.id,value)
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
            text:controls.moving
                ?(controls.playing?(!controls.optical&&(!controls.bodyAvailable||controls.draft.waterGeometry!=="body")&&controls.draft.reliefSettings.height===0||controls.settings.amplitude===0||controls.draft.density===0||controls.draft.strength===0?"Flow ready // no visible relief.":"Flow active when visible."):"Flow suspended at the current surface.")
                :controls.optical?"Play Flow to animate light seams. Optical approximation, not physical refraction.":"Play Flow to animate the 3D surface."
            color:Colors.cyan;font.pixelSize:9
        }
    }
