import QtQuick
import "../components"
import "CreationStationButtonPolicy.js" as Policy

Column {
    id:controls
    objectName:"creationStationButtonMechanics"
    required property string family
    required property var settings
    required property var specimen
    required property var eventCounts
    signal parameterRequested(string key,var value)
    signal resetRequested()
    property string page:"shape"
    readonly property string currentShape:read("shape")
    readonly property bool actionFamily:Policy.actionFamily(family)
    readonly property var pages:[{id:"shape",label:"Shape"},{id:"motion",label:"Motion"},{id:"input",label:"Input"}]
    function read(key){return key==="height"?settings?.height??Math.round(specimen?.height??32):Policy.value(settings,family,key);}
    function descriptors(){
        if(page==="shape")return [
            {key:"shape",label:"FACE FORM",kind:"choice",choices:[{id:"reference",label:"Reference"},{id:"square",label:"Square"},{id:"rounded",label:"Rounded"},{id:"circle",label:"Circle"}]},
            ...(["reference","rounded"].includes(currentShape)?[{key:"height",label:"HEIGHT",kind:"number"}]:[]),
            ...(currentShape==="rounded"?[{key:"radius",label:"CORNER RADIUS",kind:"number"}]:[])];
        if(page==="motion")return [
            {key:"hoverScale",label:"HOVER SCALE",kind:"number",unit:"%"},
            {key:"pressScale",label:"PRESS SCALE",kind:"number",unit:"%"},
            {key:"pressOffsetX",label:"PRESS X",kind:"number",unit:"px"},{key:"pressOffsetY",label:"PRESS Y",kind:"number",unit:"px"},
            {key:"motionDuration",label:"MOTION DURATION",kind:"number",unit:"ms"}];
        return [
            {key:"interactive",label:"INTERACTIVE",kind:"toggle"},
            ...(actionFamily?[{key:"available",label:"AVAILABLE",kind:"toggle"},{key:"leftHoldEnabled",label:"LEFT HOLD",kind:"toggle"},
                {key:"leftDoubleClickEnabled",label:"DOUBLE CLICK",kind:"toggle"}]:[]),
            {key:"activationPolicy",label:"LOCAL INTENT",kind:"choice",choices:[{id:"reference",label:family==="mode"||family==="trash"?"Toggle":"Reference"},{id:"observe",label:"Observe only"}]}];
    }
    spacing:4
    Row {
        width:parent.width;height:25;spacing:3
        Repeater {
            model:controls.pages
            ModeButton {
                required property var modelData
                objectName:"creationStationButtonPage_"+modelData.id
                width:(parent.width-6)/3;height:parent.height;textOnly:true;bordered:false;labelFontSize:9
                labelText:modelData.label;selected:controls.page===modelData.id
                Accessible.name:modelData.label+" button mechanics"
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:controls.page=modelData.id
                Keys.onReturnPressed:controls.page=modelData.id
                Keys.onSpacePressed:controls.page=modelData.id
            }
        }
    }
    Repeater {
        model:controls.descriptors()
        Column {
            id:setting
            required property var modelData
            width:controls.width;spacing:1
            readonly property var current:controls.read(modelData.key)
            GohuText {
                width:parent.width;height:12
                text:modelData.label+" // "+modelData.key
                color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            Loader {
                width:parent.width;height:24
                sourceComponent:modelData.kind==="number"?numeric:modelData.kind==="toggle"?toggle:choice
            }
            Component {
                id:numeric
                Row {
                    width:setting.width;height:24;spacing:3
                    SelectorSlider {
                        objectName:"creationStationButtonSlider_"+setting.modelData.key
                        width:Math.max(1,parent.width-42);height:parent.height
                        selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                        minimumValue:Policy.ranges[setting.modelData.key][0];maximumValue:Policy.ranges[setting.modelData.key][1]
                        valueStep:1;currentValue:setting.current;showIndexReadout:false
                        responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                        Accessible.name:setting.modelData.key
                        onValueRequested:value=>controls.parameterRequested(setting.modelData.key,value)
                    }
                    GohuText {width:39;height:parent.height;text:setting.current+(setting.modelData.unit??"");font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
                }
            }
            Component {
                id:toggle
                ModeButton {
                    objectName:"creationStationButtonToggle_"+setting.modelData.key
                    width:setting.width;height:24;textOnly:true;bordered:false;labelFontSize:9
                    labelText:setting.current?"ON":"OFF";selected:setting.current
                    Accessible.name:setting.modelData.key;activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    function choose(){controls.parameterRequested(setting.modelData.key,!setting.current)}
                    onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
                }
            }
            Component {
                id:choice
                Row {
                    width:setting.width;height:24;spacing:3
                    Repeater {
                        model:setting.modelData.choices
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationButtonChoice_"+setting.modelData.key+"_"+modelData.id
                            width:(parent.width-3*(setting.modelData.choices.length-1))/setting.modelData.choices.length;height:parent.height
                            textOnly:true;bordered:false;labelFontSize:9;labelText:modelData.label;selected:setting.current===modelData.id
                            Accessible.name:setting.modelData.key+" "+modelData.label
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function choose(){controls.parameterRequested(setting.modelData.key,modelData.id)}
                            onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
                        }
                    }
                }
            }
        }
    }
    GohuText {
        width:parent.width;height:24;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:9
        text:controls.page==="shape"?"Rectangle.radius / width / height // paint contour; pointer allocation stays rectangular."
            :controls.page==="motion"?"Item.scale / Translate.x,y / NumberAnimation.duration // actual local transforms."
            :"Actual native signals // press "+(controls.eventCounts.press??0)+", release "+(controls.eventCounts.release??0)
                +", click "+(controls.eventCounts.click??0)+", hold "+(controls.eventCounts.hold??0)+", double "+(controls.eventCounts.double??0)
    }
    ModeButton {resetArtwork:true;
        objectName:"creationStationButtonResetMechanics"
        width:parent.width;height:26;textOnly:true;bordered:false;labelFontSize:9;labelText:"RESET MECHANICS"
        Accessible.name:"Reset selected button mechanics only"
        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
        onTriggered:controls.resetRequested()
        Keys.onReturnPressed:controls.resetRequested()
        Keys.onSpacePressed:controls.resetRequested()
    }
}
