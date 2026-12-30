import QtQuick
import "../components"

// Scoped authoring specimen. This owner never registers a global trigger or
// modifies another module; the real button receives its own typed recipe.
Item {
    id:pane
    objectName:"creationStationInteractionPane"
    implicitHeight:body.implicitHeight
    property string selectedEdge:"hover-enter"
    property string selectedState:"hover"
    readonly property var edges:["hover-enter","hover-leave","press","release"]
    readonly property var states:["idle","hover","press"]
    readonly property var easingIds:["linear","in-quad","out-cubic","in-out-quad"]
    readonly property var tones:[{id:"cyan",hex:"#00FFFF"},{id:"magenta",hex:"#FF00FF"},{id:"yellow",hex:"#FFFF00"},{id:"white",hex:"#FFFFFF"}]
    property var recipe:initial()
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>pane.recipe
        restore:value=>pane.restoreRecipe(value)
    }
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function undoEdit(){return editHistory.traverse(false);}
    function redoEdit(){return editHistory.traverse(true);}
    function restoreRecipe(value){if(!fx.applyTransition(value))return false;recipe=value;return true;}
    readonly property var applied:fx.transitionRecord
    readonly property int clicks:button.clickCount
    function initial(){
        return {version:1,target:{scope:"action-button",id:"interaction-specimen"},
            states:{idle:{color:"#00FFFF",opacity:.08},hover:{color:"#00FFFF",opacity:.94},
                press:{color:"#FF00FF",opacity:.30}},
            edges:{"hover-enter":{durationMs:360,easing:"out-cubic"},
                "hover-leave":{durationMs:280,easing:"in-out-quad"},
                press:{durationMs:160,easing:"out-cubic"},release:{durationMs:260,easing:"out-cubic"}}};
    }
    function replace(next){
        const before=editHistory.snap();if(!restoreRecipe(next))return false;
        editHistory.record(before);return true;
    }
    function editEdge(field,value){
        const next=JSON.parse(JSON.stringify(recipe));next.edges[selectedEdge][field]=value;return replace(next);
    }
    function editState(field,value){
        const next=JSON.parse(JSON.stringify(recipe));next.states[selectedState][field]=value;return replace(next);
    }
    Component.onCompleted:replace(recipe)
    Column {
        id:body
        anchors.fill:parent;spacing:5
        Row {
            width:parent.width;height:20;spacing:3
            GohuText {width:Math.max(0,parent.width-70);height:parent.height;text:"INTERACTION // LOCAL BUTTON PREVIEW";color:Colors.white;font.pixelSize:10;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
            CreationStationEditorHistoryButtons {owner:pane;namePrefix:"creationStationInteractionHistory";height:parent.height}
        }
        SectionFrame {
            width:parent.width;height:80;inset:6;fillColor:Colors.black;fillOpacity:.5;borderColor:Colors.cyan;borderOpacity:.4
            ActionButton {
                id:button;objectName:"interactionPreviewButton"
                width:Math.min(parent.width-20,190);height:45;anchors.centerIn:parent
                label:"HOVER / PRESS / RELEASE";eventFx:fx
                property int clickCount:0
                onLeftClicked:clickCount++
                ActionButtonEventFx {id:fx;target:button;targetId:"interaction-specimen"}
            }
            GohuText {anchors.bottom:parent.bottom;anchors.right:parent.right;text:fx.transitionState.toUpperCase()+" // "+Math.round(button.effectiveContentGlowOpacity*100)+"%";font.pixelSize:9;color:Colors.cyan}
        }
        GohuText {width:parent.width;height:14;text:"STATE TARGET // GLOW";color:Colors.white;font.pixelSize:10}
        Row {
            width:parent.width;height:25;spacing:3
            Repeater {model:pane.states
                ActionButton {required property string modelData;width:(parent.width-6)/3;height:parent.height;label:modelData.toUpperCase();labelPixelSize:10;selected:pane.selectedState===modelData
                    objectName:"interactionState-"+modelData;onTriggered:pane.selectedState=modelData}
            }
        }
        Row {
            width:parent.width;height:26;spacing:3
            GohuText {width:52;height:parent.height;text:"Opacity";font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
            SelectorSlider {objectName:"interactionStateOpacity";width:Math.max(1,parent.width-98);height:parent.height;selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:100;valueStep:1;currentValue:Math.round(pane.recipe.states[pane.selectedState].opacity*100)
                showIndexReadout:false;responsiveHardware:true;Accessible.name:"State glow opacity";onValueRequested:v=>pane.editState("opacity",Math.round(v)/100)}
            GohuText {width:40;height:parent.height;text:Math.round(pane.recipe.states[pane.selectedState].opacity*100)+"%";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        }
        Row {
            width:parent.width;height:24;spacing:3
            Repeater {model:pane.tones
                CreationStationSwatchButton {
                    swatchInk:modelData.hex;required property var modelData;width:(parent.width-9)/4;height:parent.height;label:modelData.id.toUpperCase();labelPixelSize:9;accentColor:modelData.hex;selected:pane.recipe.states[pane.selectedState].color===modelData.hex
                    objectName:"interactionColor-"+modelData.id;onTriggered:{forceActiveFocus();pane.editState("color",modelData.hex)}}
            }
        }
        GohuText {width:parent.width;height:14;text:"TRANSITION // DURATION + EASING";color:Colors.white;font.pixelSize:10}
        Row {
            width:parent.width;height:25;spacing:3
            Repeater {model:pane.edges
                ActionButton {required property string modelData;width:(parent.width-9)/4;height:parent.height;label:modelData.toUpperCase();labelPixelSize:9;selected:pane.selectedEdge===modelData
                    objectName:"interactionEdge-"+modelData;onTriggered:pane.selectedEdge=modelData}
            }
        }
        Row {
            width:parent.width;height:26;spacing:3
            GohuText {width:52;height:parent.height;text:"Duration";font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
            SelectorSlider {objectName:"interactionDuration";width:Math.max(1,parent.width-112);height:parent.height;selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:5000;valueStep:25;currentValue:pane.recipe.edges[pane.selectedEdge].durationMs
                showIndexReadout:false;responsiveHardware:true;Accessible.name:"Interaction duration in milliseconds";onValueRequested:v=>pane.editEdge("durationMs",Math.round(v))}
            GohuText {width:54;height:parent.height;text:pane.recipe.edges[pane.selectedEdge].durationMs+"ms";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        }
        Row {
            width:parent.width;height:25;spacing:3
            Repeater {model:pane.easingIds
                ActionButton {required property string modelData;width:(parent.width-9)/4;height:parent.height;label:modelData.toUpperCase();labelPixelSize:9;selected:pane.recipe.edges[pane.selectedEdge].easing===modelData
                    objectName:"interactionEase-"+modelData;onTriggered:{forceActiveFocus();pane.editEdge("easing",modelData)}}
            }
        }
        ActionButton {objectName:"interactionReset";width:parent.width;height:25;label:"RESET LOCAL RECIPE";onTriggered:{forceActiveFocus();pane.replace(pane.initial())}}
        GohuText {width:parent.width;height:14;text:"LOCAL PREVIEW // NO LIVE ASSIGNMENT OR SAVE";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
    }
}
