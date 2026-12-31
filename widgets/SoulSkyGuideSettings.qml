import QtQuick
import "../components"
import qs.services.location
import "SoulAstroObserver.js" as Observer
import "SoulTransparencyPaint.js" as Guide

Column{
    id:panel
    required property var doc
    spacing:3
    property bool draftOnly:false
    property bool settingsBorders:false
    property string objectPrefix:"soulSkyGuide"
    property string mode:draftOnly?"random":doc?.selectedBoard?.skyGuide?.mode??"random"
    property string notice:""
    signal previewInputChanged()
    onModeChanged:if(draftOnly)previewInputChanged()
    onObserverChanged:if(draftOnly)previewInputChanged()
    onCpuPlaceChanged:if(draftOnly)previewInputChanged()
    property string observer:current?.observer==="cpu"?"cpu":"manual"
    // A fixed saved observer is already pinned; the owner is consulted only
    // for an explicit new source selection or subsequent Apply.
    property bool cpuRequested:false
    readonly property var cpuPlace:observer==="cpu"&&(draftOnly||cpuRequested||mode==="live")&&["fixed","live"].includes(mode)?Observer.admittedPlace(PlaceRegistry.storageState,PlaceRegistry.effectivePlace):null
    readonly property var current:draftOnly?null:doc?.selectedBoard?.skyGuide??null
    function restoreDraftGuide(value){
        if(!draftOnly)return false;
        if(value===null){mode="random";observer="manual";cpuRequested=false;notice="";return true;}
        if(value?.observer==="cpu"&&["fixed","live"].includes(value.mode)){
            if(value.mode==="live"){if(Object.keys(value).length!==2)return false;}
            else if(!doc.validSkyGuide(value)&&!(Object.keys(value).length===3&&doc.validSkyGuide({mode:"fixed",lat:0,lon:0,utc:value.utc})))return false;
            mode=value.mode;observer="cpu";cpuRequested=true;
            if(mode==="fixed")utcField.text=value.utc;
            notice="";return true;
        }
        if(!doc.validSkyGuide(value))return false;
        mode=value.mode;observer="manual";cpuRequested=false;
        if(["fixed","live"].includes(mode)){lat.text=String(value.lat);lon.text=String(value.lon);utcField.text=value.utc;}
        notice="";return true;
    }
    function draftObserverPreference(){
        if(observer!=="cpu"||!["fixed","live"].includes(mode))return draftGuide();
        return mode==="fixed"?{mode:mode,observer:"cpu",utc:utcField.text.trim()}:{mode:mode,observer:"cpu"};
    }
    function draftGuide(){
        if(mode==="random")return null;
        if(mode==="checker")return {mode:"checker"};
        if(observer==="cpu"){
            const place=Observer.admittedPlace(PlaceRegistry.storageState,PlaceRegistry.effectivePlace);
            const value=Observer.draftGuide(mode,place,mode==="fixed"?utcField.text.trim():new Date().toISOString().slice(0,19));
            if(!value||!doc.validSkyGuide(value)){notice="CPU++ LOCATION UNAVAILABLE // CHOOSE MANUAL";return false;}
            return value;
        }
        const value={mode:mode,lat:Number(lat.text),lon:Number(lon.text),utc:mode==="fixed"?utcField.text.trim():new Date().toISOString().slice(0,19)};
        return lat.text.trim()&&lon.text.trim()&&doc.validSkyGuide(value)?value:false;
    }
    Connections{target:panel.doc;function onSelectedIdChanged(){if(panel.draftOnly)return;panel.mode=panel.current?.mode??"random";panel.observer=panel.current?.observer==="cpu"?"cpu":"manual";panel.cpuRequested=false;lat.text=String(panel.current?.lat??0);lon.text=String(panel.current?.lon??0);utcField.text=panel.current?.utc??new Date().toISOString().slice(0,19);panel.notice="";}}
    component GuideLabel:GohuText{id:ink;PrismTextGlow{labelItem:ink;solidColorEnabled:true;solidColor:Colors.white;strength:panel.draftOnly ? .55 : 0;visible:panel.draftOnly;z:-1}}
    GuideLabel{width:parent.width;text:panel.draftOnly?"TRANSPARENCY SKY":"TRANSPARENCY SKY // ACTIVE CANVAS";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
    Row{
        objectName:panel.objectPrefix+"DensityRow";width:parent.width;height:24;spacing:3;visible:!panel.draftOnly
        GuideLabel{id:densityLabel;width:Math.min(105,parent.width*.48);height:parent.height;text:"GUIDE DENSITY · "+Guide.coverage(panel.doc?.selectedBoard?.guideOpacity)+"%";font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        SelectorSlider{objectName:panel.objectPrefix+"Density";width:Math.max(0,parent.width-densityLabel.width-3);height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1;horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan;enabledSlider:!!panel.doc?.selectedBoard;minimumValue:0;maximumValue:100;valueStep:1;currentValue:Guide.coverage(panel.doc?.selectedBoard?.guideOpacity);Accessible.name:"Transparency guide density, preview only";onValueRequested:value=>panel.doc.setGuideOpacity(Math.round(value))}
    }
    Grid{
        id:guideModes;width:parent.width;height:implicitHeight;spacing:2
        columns:panel.draftOnly&&width<280?2:4
        Repeater{
            model:[{id:"random",label:"RANDOM"},{id:"checker",label:"CHECKER"},{id:"fixed",label:"ASTRO FIXED"},{id:"live",label:"ASTRO LIVE"}]
            SoulSettingsModeButton{
                required property var modelData
                objectName:panel.objectPrefix+"Mode_"+modelData.id;width:(guideModes.width-(guideModes.columns-1)*guideModes.spacing)/guideModes.columns;height:24;textOnly:true;labelFontSize:9;bordered:panel.draftOnly||panel.settingsBorders;idleBorderGlowEnabled:panel.settingsBorders
                labelText:modelData.label;selected:panel.mode===modelData.id
                onTriggered:{panel.mode=modelData.id;if(["random","checker"].includes(panel.mode)&&!panel.draftOnly){panel.doc.setSkyGuide(panel.mode);panel.notice=panel.mode==="random"?"RANDOM GUIDE":"CHECKERBOARD GUIDE";}}
            }
        }
    }
    Grid{
        id:observerModes;width:parent.width;height:implicitHeight;spacing:2;visible:["fixed","live"].includes(panel.mode)
        columns:panel.draftOnly&&width<205?1:2
        SoulSettingsModeButton{objectName:panel.objectPrefix+"Observer_manual";width:(observerModes.width-(observerModes.columns-1)*observerModes.spacing)/observerModes.columns;height:24;textOnly:true;bordered:panel.draftOnly||panel.settingsBorders;idleBorderGlowEnabled:panel.settingsBorders;labelText:"MANUAL OBSERVER";labelFontSize:9;selected:panel.observer==="manual";onTriggered:{panel.observer="manual";panel.cpuRequested=false;panel.notice="";}}
        SoulSettingsModeButton{objectName:panel.objectPrefix+"Observer_cpu";width:(observerModes.width-(observerModes.columns-1)*observerModes.spacing)/observerModes.columns;height:24;textOnly:true;bordered:panel.draftOnly||panel.settingsBorders;idleBorderGlowEnabled:panel.settingsBorders;labelText:"USE CPU++ LOCATION";labelFontSize:9;selected:panel.observer==="cpu";onTriggered:{panel.observer="cpu";panel.cpuRequested=true;panel.notice="";}}
    }
    GuideLabel{
        objectName:panel.objectPrefix+"CpuLocationStatus";width:parent.width;visible:["fixed","live"].includes(panel.mode)&&panel.observer==="cpu"
        text:panel.mode==="fixed"&&!panel.draftOnly&&!panel.cpuRequested&&panel.current?.observer==="cpu"?"PINNED CPU++ OBSERVER // "+panel.current.lat+", "+panel.current.lon+" • "+panel.current.utc+" UTC":
            panel.cpuPlace?(panel.mode==="fixed"?"CPU++ LOCATION // PIN COORDINATES AT CREATE / APPLY":"CPU++ LOCATION // FOLLOW HOME / EXPLORE"):"CPU++ LOCATION UNAVAILABLE // MANUAL AVAILABLE"
        font.pixelSize:9;color:panel.cpuPlace?Colors.cyan:Colors.yellow;wrapMode:Text.Wrap
    }
    Row{
        width:parent.width;height:23;spacing:3;visible:["fixed","live"].includes(panel.mode)&&panel.observer==="manual"
        GuideLabel{width:30;height:parent.height;text:"LAT";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(20,(parent.width-78)/2);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"LatitudeFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            ApolloTextInput{id:lat;objectName:panel.objectPrefix+"Latitude";onTextChanged:if(panel.draftOnly)panel.previewInputChanged();anchors.fill:parent;anchors.margins:3;text:String(panel.current?.lat??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter}
        }
        GuideLabel{width:33;height:parent.height;text:"LON";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(20,(parent.width-78)/2);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"LongitudeFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            ApolloTextInput{id:lon;objectName:panel.objectPrefix+"Longitude";onTextChanged:if(panel.draftOnly)panel.previewInputChanged();anchors.fill:parent;anchors.margins:3;text:String(panel.current?.lon??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter}
        }
    }
    Row{
        width:parent.width;height:23;spacing:3;visible:panel.mode==="fixed"
        GuideLabel{width:30;height:parent.height;text:"UTC";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(0,parent.width-33);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"UtcFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            ApolloTextInput{id:utcField;objectName:panel.objectPrefix+"Utc";onTextChanged:if(panel.draftOnly)panel.previewInputChanged();anchors.fill:parent;anchors.margins:3;text:panel.current?.utc??new Date().toISOString().slice(0,19);color:Colors.white;font.pixelSize:10;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter;maximumLength:19}
        }
    }
    Row{
        width:parent.width;height:24;spacing:2;visible:!panel.draftOnly&&["fixed","live"].includes(panel.mode)
        GuideLabel{width:Math.max(0,parent.width-86);height:parent.height;text:panel.mode==="fixed"?"PIN SELECTED UTC":"UPDATE EVERY MINUTE";font.pixelSize:9;color:Colors.white;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        SoulSettingsModeButton{objectName:"soulSkyGuideApply";width:84;height:24;textOnly:true;bordered:panel.settingsBorders;idleBorderGlowEnabled:panel.settingsBorders;labelText:"APPLY";labelFontSize:10
            onTriggered:{
                const value=panel.draftGuide();
                if(!value||!panel.doc.setSkyGuide(value.mode,value.lat,value.lon,value.utc,value.observer??"manual"))panel.notice="INVALID OBSERVER";
                else {panel.cpuRequested=false;panel.notice="LOCAL ASTROTERM GUIDE // "+(panel.mode==="fixed"?"FIXED UTC":"LIVE UTC");}
            }
        }
    }
    Row{
        width:parent.width;height:24;spacing:2;visible:!panel.draftOnly&&["fixed","live"].includes(panel.current?.mode)
        ModeButton{objectName:"soulSkyIssToggle";width:Math.max(0,parent.width-76);height:24;textOnly:true;labelText:"ISS TRACKER";labelFontSize:10;selected:panel.doc.selectedBoard?.skyIss===true;onTriggered:panel.doc.setSkyIss(!selected)}
        ModeButton{objectName:"soulSkyIssRetry";width:74;height:24;textOnly:true;labelText:"RETRY GP";labelFontSize:9;enabled:panel.doc.selectedBoard?.skyIss===true;onTriggered:panel.doc.requestIssRetry()}
    }
    Row{
        width:parent.width;height:25;spacing:3;visible:!panel.draftOnly&&panel.doc.selectedBoard?.skyIss===true&&["fixed","live"].includes(panel.current?.mode)
        SoulDependencySetupButton{id:dependencySetup;objectName:"soulSkyIssDependencySetup";width:Math.min(105,parent.width*.48);height:parent.height}
        GuideLabel{width:Math.max(0,parent.width-dependencySetup.width-3);height:parent.height;font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;text:dependencySetup.status==="review-requested"?"REVIEW TERMINAL REQUESTED":dependencySetup.status==="ready"?"SYSTEM IMPORT VERIFIED":dependencySetup.status||"FEDORA PACKAGE SETUP"}
    }
    GuideLabel{width:parent.width;height:22;visible:!panel.draftOnly&&panel.doc.selectedBoard?.skyIss===true&&["fixed","live"].includes(panel.current?.mode);text:"LOCAL ISS SGP4 • PUBLIC GP CACHE ≥2H";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    GuideLabel{width:parent.width;height:18;text:panel.notice||"PREVIEW ONLY • NO LOCATION AUTO-DETECTION";font.pixelSize:9;color:Colors.white;elide:Text.ElideRight}
}
