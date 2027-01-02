import QtQuick
import "../components"
import "CreationStationScrollbarPolicy.js" as Policy

Column {
    id:controls
    objectName:"creationStationScrollbarControls"
    required property var settings
    required property var paletteDraft
    required property var specimen
    signal parameterRequested(string key,var value)
    signal resetRequested()
    property string page:"rail"
    property string plane:"railColor"
    readonly property string selectedHandleStyle:value("handleStyle")
    readonly property var pages:[{id:"rail",label:"Rail"},{id:"handle",label:"Handle"},{id:"rules",label:"Rules"},{id:"feel",label:"Feel"}]
    readonly property var colorPlanes:page==="rail"?[{id:"railColor",label:"Rail"},{id:"railBorderColor",label:"Border"},{id:"railGlowColor",label:"Glow"}]:
        page==="handle"?[{id:"handleColor",label:"Handle"},{id:"handleBorderColor",label:"Border"}]:
        page==="feel"?[{id:"pressedHandleColor",label:"Press color"}]:[]
    function choosePage(key){
        if(!pages.some(p=>p.id===key))return false;
        page=key;plane=colorPlanes[0]?.id??"";return true;
    }
    function value(key){return Policy.value(settings,key)}
    function descriptors(){
        if(page==="rail")return [
            {key:"railWidth",label:"WIDTH",kind:"number"},{key:"railRadius",label:"RADIUS",kind:"number"},
            {key:"railOpacity",label:"OPACITY",kind:"number",unit:"%"},{key:"railBorderWidth",label:"BORDER",kind:"number"},
            {key:"railGlowEnabled",label:"GLOW",kind:"toggle"}];
        if(page==="handle")return [
            {key:"handleStyle",label:"SHAPE",kind:"choice",choices:[{id:"bar",label:"Bar"},{id:"circle",label:"Circle"},{id:"ellipse",label:"Ellipse"},{id:"radius",label:"Radius"},{id:"chamfer",label:"Chamfer"},{id:"polygon",label:"Polygon"},{id:"star",label:"Star"}]},
            ... (["circle","polygon","star"].includes(selectedHandleStyle)?[
                {key:"starHandleSize",label:"HANDLE SIZE",kind:"number"}]:[
                {key:"barHandleWidth",label:"WIDTH",kind:"number"},
                {key:"minimumHandleHeight",label:"MIN LENGTH",kind:"number"},{key:"maximumBarHandleHeight",label:"MAX (0=AUTO)",kind:"number"}]),
            ... (selectedHandleStyle==="bar"?[{key:"barHandleRadius",label:"RADIUS",kind:"number"}]:selectedHandleStyle==="radius"?[{key:"handleCornerRadius",label:"RADIUS",kind:"number"}]:[]),
            ... (selectedHandleStyle==="chamfer"?[{key:"handleChamfer",label:"CUT",kind:"number"}]:[]),
            ... (selectedHandleStyle==="polygon"?[{key:"handlePolygonSides",label:"SIDES",kind:"number"}]:[]),
            ... (selectedHandleStyle==="star"?[{key:"handleStarPoints",label:"POINTS",kind:"number"},{key:"handleStarInner",label:"VALLEY",kind:"number"},{key:"handleStarCurved",label:"CURVED",kind:"toggle"}]:[]),
            {key:"handleBorderWidth",label:"BORDER",kind:"number"},
            {key:"handleOpacity",label:"OPACITY",kind:"number",unit:"%"},{key:"handleGlowEnabled",label:"GLOW",kind:"toggle"}];
        if(page==="rules")return [
            {key:"boxTopInset",label:"TOP END",kind:"number"},{key:"boxBottomInset",label:"BOTTOM END",kind:"number"},
            {key:"trackClickMode",label:"TRACK CLICK",kind:"choice",choices:[{id:"jump",label:"Jump"},{id:"page",label:"Page"}]},
            {key:"clickToJump",label:"JUMP ENABLED",kind:"toggle",requiresJump:true},{key:"interactive",label:"INTERACTIVE",kind:"toggle"},
            {key:"wheelEnabled",label:"WHEEL",kind:"toggle"},{key:"keyboardEnabled",label:"KEYBOARD",kind:"toggle"},
            {key:"preserveDragOffset",label:"GRAB OFFSET",kind:"toggle"}];
        return [
            {key:"useSystemScrollSensitivity",label:"SYSTEM SPEED",kind:"toggle"},
            {key:"wheelStep",label:"WHEEL STEP",kind:"number",disabledWhen:"useSystemScrollSensitivity"},
            {key:"reverseWheelDirection",label:"REVERSE WHEEL",kind:"toggle"},
            {key:"interactionStyle",label:"PRESS STYLE",kind:"choice",choices:[{id:"progressive",label:"Progressive"},{id:"distinct",label:"Distinct"}]},
            {key:"pressedHandleScale",label:"PRESS SCALE",kind:"number",unit:"%",requiresDistinct:true}];
    }
    spacing:4
    GohuText {width:parent.width;text:"SCROLLBAR // ACTUAL QML SETTINGS";font.pixelSize:10;color:Colors.white;elide:Text.ElideRight}
    Row {
        width:parent.width;height:25;spacing:3
        Repeater {
            model:controls.pages
            ModeButton {
                required property var modelData
                objectName:"creationStationScrollbarPage_"+modelData.id
                width:(parent.width-9)/4;height:parent.height
                textOnly:true;bordered:false;labelFontSize:9;labelText:modelData.label
                selected:controls.page===modelData.id
                Accessible.name:modelData.label+" scrollbar settings"
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onTriggered:controls.choosePage(modelData.id)
                Keys.onReturnPressed:controls.choosePage(modelData.id)
                Keys.onSpacePressed:controls.choosePage(modelData.id)
            }
        }
    }
    Column {
        width:parent.width;spacing:3;visible:controls.colorPlanes.length>0
        Row {
            width:parent.width;height:23;spacing:3
            Repeater {
                model:controls.colorPlanes
                ModeButton {
                    required property var modelData
                    objectName:"creationStationScrollbarColorPlane_"+modelData.id
                    width:(parent.width-Math.max(0,controls.colorPlanes.length-1)*3)/Math.max(1,controls.colorPlanes.length);height:parent.height
                    textOnly:true;bordered:false;labelFontSize:9;labelText:modelData.label
                    selected:controls.plane===modelData.id
                    Accessible.name:modelData.id
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:controls.plane=modelData.id
                    Keys.onReturnPressed:controls.plane=modelData.id
                    Keys.onSpacePressed:controls.plane=modelData.id
                }
            }
        }
        GohuText {
            width:parent.width;height:12
            text:controls.plane+" // "+(controls.specimen?String(controls.specimen[controls.plane]??""):"")
            color:Colors.cyan;font.pixelSize:8;elide:Text.ElideRight
        }
        Item {
            id:paletteHost
            width:parent.width;height:30+paletteBar.reservedExtent+2
            Flickable {
                id:scrollColorView
                objectName:"creationStationScrollbarPalette"
                anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
                height:30;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick
                contentWidth:Math.max(width,(controls.paletteDraft?.swatchNames.length??0)*34-2)
                contentHeight:height;interactive:contentWidth>width
                function revealTarget(item){
                    if(!item||!item.activeFocus)return;
                    const p=item.mapToItem(scrollColorView,0,0).x;
                    const delta=p<0?p:p+item.width>width?p+item.width-width:0;
                    contentX=Math.max(0,Math.min(contentWidth-width,contentX+delta));
                }
                Row {
                    width:scrollColorView.contentWidth;height:scrollColorView.height;spacing:2
                    Repeater {
                        model:controls.paletteDraft?.swatchNames??[]
                        CreationStationSwatchButton {
                            swatchInk:controls.paletteDraft.colorFor(modelData)
                            id:inkButton
                            required property string modelData
                            objectName:"creationStationScrollbarInk_"+modelData
                            width:32;height:30;label:"";showLabel:false;contentGlowEnabled:false
                            idleFillColor:swatch.faceFill
                            Accessible.name:controls.paletteDraft.labelFor(modelData)+" scrollbar color"
                            activeFocusOnTab:visible&&enabled
                            onActiveFocusChanged:if(activeFocus)Qt.callLater(()=>scrollColorView.revealTarget(inkButton))
                            function choose(){controls.parameterRequested(controls.plane,String(controls.paletteDraft.colorFor(modelData)))}
                            onLeftClicked:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
                            onWheel:wheel=>paletteBar.handleWheel(wheel)
                            CreationStationColorSwatch {id:swatch;anchors.fill:parent;anchors.margins:2;ink:controls.paletteDraft.colorFor(modelData)}
                        }
                    }
                }
            }
            NeonScrollBar {
                id:paletteBar;objectName:"creationStationScrollbarPaletteBar"
                flickable:scrollColorView;geometryMode:"box";geometryHost:paletteHost
                orientation:Qt.Horizontal;barAreaWidth:6;barHandleWidth:5;railWidth:2
                handleStyle:"bar";visible:scrollable
            }
        }
    }
    Repeater {
        model:controls.descriptors()
        Column {
            id:setting
            required property var modelData
            width:controls.width;spacing:1
            readonly property var current:controls.value(modelData.key)
            enabled:(!modelData.disabledWhen||!controls.value(modelData.disabledWhen))&&(!modelData.requiresDistinct||controls.value("interactionStyle")==="distinct")&&(!modelData.requiresJump||controls.value("trackClickMode")==="jump");opacity:enabled?1:.45
            GohuText {
                width:parent.width;height:12
                text:modelData.label+" // "+modelData.key
                color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            Loader {
                width:parent.width;height:modelData.kind==="choice"&&modelData.choices.length>4?78:24
                sourceComponent:modelData.kind==="number"?numberControl:modelData.kind==="toggle"?toggleControl:choiceControl
            }
            Component {
                id:numberControl
                Row {
                    width:setting.width;height:24;spacing:3
                    SelectorSlider {
                        objectName:"creationStationScrollbarSlider_"+setting.modelData.key
                        width:Math.max(1,parent.width-39);height:parent.height
                        selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                        minimumValue:Policy.ranges[setting.modelData.key][0];maximumValue:Policy.ranges[setting.modelData.key][1]
                        valueStep:1;currentValue:setting.current
                        showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                        accentColor:Colors.cyan;Accessible.name:setting.modelData.key
                        onValueRequested:v=>controls.parameterRequested(setting.modelData.key,v)
                    }
                    GohuText {width:36;height:parent.height;text:setting.current+(setting.modelData.unit??"");color:Colors.cyan;font.pixelSize:9;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
                }
            }
            Component {
                id:toggleControl
                ModeButton {
                    objectName:"creationStationScrollbarToggle_"+setting.modelData.key
                    width:setting.width;height:24;textOnly:true;bordered:false;labelFontSize:9
                    labelText:setting.current?"ON":"OFF";selected:setting.current
                    Accessible.name:setting.modelData.key;activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    function choose(){controls.parameterRequested(setting.modelData.key,!setting.current)}
                    onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
                }
            }
            Component {
                id:choiceControl
                Grid {
                    width:setting.width;columns:setting.modelData.choices.length>4?3:setting.modelData.choices.length;spacing:3
                    height:Math.ceil(setting.modelData.choices.length/columns)*27-3
                    Repeater {
                        model:setting.modelData.choices
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationScrollbarChoice_"+setting.modelData.key+"_"+modelData.id
                            width:(parent.width-3*(parent.columns-1))/parent.columns;height:24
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
        width:parent.width;height:24;wrapMode:Text.Wrap
        text:"LIVE // "+Math.round(controls.specimen?.trackLength??0)+"px rail, "
            +Math.round(controls.specimen?.activeHandleExtent()??0)+"px handle, "
            +Math.round(controls.specimen?.contentStart??0)+"…"+Math.round(controls.specimen?.contentEnd??0)+" content"
        color:Colors.cyan;font.pixelSize:9
    }
    ModeButton {resetArtwork:true;
        objectName:"creationStationScrollbarResetSettings"
        width:parent.width;height:26;textOnly:true;bordered:false;labelFontSize:9;labelText:"RESET SCROLLBAR SETTINGS"
        Accessible.name:"Reset isolated scrollbar settings"
        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
        onTriggered:controls.resetRequested()
        Keys.onReturnPressed:controls.resetRequested()
        Keys.onSpacePressed:controls.resetRequested()
    }
}
