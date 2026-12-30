import QtQuick
import "../components"
import "CreationStationDistortionRecipe.js" as Recipe

// The owner supplies elapsed time and playback; no new timer, durable
// authority, or action dispatch here. All generated output is local preview.
Item {
    id:pane
    objectName:"creationStationDistortionPane"
    property var recipe:Recipe.defaults()
    property real elapsedMs:0
    property bool playing:false
    signal playRequested()
    signal scrubRequested(real timeMs)
    signal recipeEdited(var value)
    readonly property var labels:({glitch:"Static",ripple:"Ripple",twist:"Black Hole",burst:"Burst",manifest:"Manifest",
        strength:"Strength",frequency:"Frequency",centerX:"Center X",centerY:"Center Y",durationMs:"Duration"})
    function edit(key,value){
        const next=Object.assign({},recipe)
        next[key]=value
        const valid=Recipe.normalize(next)
        if(!valid)return false
        recipeEdited(valid)
        return true
    }
    implicitHeight:layout.implicitHeight
    Column {
        id:layout; width:parent.width;spacing:4
        SectionFrame {
            width:parent.width;height:132;inset:6
            fillColor:Colors.black;fillOpacity:.7;borderColor:Colors.white;borderOpacity:.3
            CreationStationDistortionRenderer {
                objectName:"creationStationDistortionSpecimen"
                anchors.centerIn:parent
                width:Math.min(192,parent.width);height:Math.min(120,parent.height)
                recipe:pane.recipe;elapsedMs:pane.elapsedMs
                WindowPanelFrame {
                    width:parent.width*.74;height:parent.height*.72;anchors.centerIn:parent
                    fillColor:Colors.dark;borderColor:Colors.cyan;glowVisible:false
                    Rectangle {x:parent.width*.11;y:parent.height*.16;width:2;height:parent.height*.68;color:Colors.cyan}
                    Rectangle {x:parent.width*.86;y:parent.height*.16;width:2;height:parent.height*.68;color:Colors.magenta}
                    Rectangle {x:parent.width*.24;y:parent.height*.21;width:parent.width*.51;height:2;color:Colors.orange}
                    Rectangle {x:parent.width*.24;y:parent.height*.77;width:parent.width*.51;height:2;color:Colors.white}
                    GohuText {anchors.centerIn:parent;text:"PX //";font.pixelSize:18;color:Colors.white}
                }
            }
        }
        Row {
            width:parent.width;height:24;spacing:3
            Repeater {
                model:Recipe.kinds
                ModeButton {
                    required property string modelData
                    objectName:"creationStationDistortionMode_"+modelData
                    width:Math.max(1,(layout.width-12)/5);height:parent.height;textOnly:true
                    labelText:pane.labels[modelData];selected:pane.recipe.kind===modelData
                    onTriggered:pane.edit("kind",modelData)
                }
            }
        }
        Row {
            width:parent.width;height:25;spacing:3
            ActionButton {
                objectName:"creationStationDistortionPlay"
                width:65;height:parent.height;label:pane.playing?"PAUSE":"PLAY";selected:pane.playing
                onTriggered:pane.playRequested()
            }
            SelectorSlider {
                objectName:"creationStationDistortionScrub"
                width:Math.max(1,parent.width-68);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:pane.recipe.durationMs
                valueStep:1;currentValue:Math.min(pane.recipe.durationMs,Math.round(pane.elapsedMs));showIndexReadout:false
                responsiveHardware:true;accentColor:Colors.cyan;Accessible.name:"Distortion phase"
                onValueRequested:v=>pane.scrubRequested(v)
            }
        }
        Repeater {
            model:Object.keys(Recipe.limits)
            Row {
                required property string modelData
                width:layout.width;height:24;spacing:4
                GohuText {width:76;height:parent.height;text:modelData==="frequency"&&pane.recipe.kind==="twist"?"Turns":pane.labels[modelData];color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                SelectorSlider {
                    objectName:"creationStationDistortionParameter_"+modelData
                    width:Math.max(1,parent.width-76-48-8);height:parent.height
                    selectorProfile:"step";horizontalLayout:true
                    minimumValue:Recipe.limits[modelData][0];maximumValue:Recipe.limits[modelData][1]
                    valueStep:1;currentValue:pane.recipe[modelData];showIndexReadout:false
                    responsiveHardware:true;accentColor:Colors.cyan;Accessible.name:modelData==="frequency"&&pane.recipe.kind==="twist"?"Turns":pane.labels[modelData]
                    onValueRequested:v=>pane.edit(modelData,Math.round(v))
                }
                GohuText {width:48;height:parent.height;text:pane.recipe[modelData]+(modelData==="durationMs"?"ms":"");color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            }
        }
        Row {
            width:parent.width;height:24;spacing:3
            Repeater {
                model:["linear","smooth","out"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationDistortionEase_"+modelData
                    width:Math.max(1,(layout.width-6)/3);height:parent.height;textOnly:true
                    labelText:modelData.toUpperCase();selected:pane.recipe.easing===modelData
                    onTriggered:pane.edit("easing",modelData)
                }
            }
        }
    }
}
