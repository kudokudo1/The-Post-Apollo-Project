import QtQuick
import "../components"

Column{
    id:panel
    required property var doc
    spacing:3
    property bool draftOnly:false
    property string objectPrefix:"soulSkyGuide"
    property string mode:draftOnly?"random":doc?.selectedBoard?.skyGuide?.mode??"random"
    property string notice:""
    readonly property var current:draftOnly?null:doc?.selectedBoard?.skyGuide??null
    function draftGuide(){
        if(mode==="random")return null;
        if(mode==="checker")return {mode:"checker"};
        const value={mode:mode,lat:Number(lat.text),lon:Number(lon.text),utc:mode==="fixed"?utcField.text.trim():new Date().toISOString().slice(0,19)};
        return lat.text.trim()&&lon.text.trim()&&doc.validSkyGuide(value)?value:false;
    }
    Connections{target:panel.doc;function onSelectedIdChanged(){if(panel.draftOnly)return;panel.mode=panel.current?.mode??"random";lat.text=String(panel.current?.lat??0);lon.text=String(panel.current?.lon??0);utcField.text=panel.current?.utc??new Date().toISOString().slice(0,19);panel.notice="";}}
    GohuText{width:parent.width;text:panel.draftOnly?"TRANSPARENCY SKY":"TRANSPARENCY SKY // ACTIVE CANVAS";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
    Row{
        width:parent.width;height:24;spacing:2
        Repeater{
            model:[{id:"random",label:"RANDOM"},{id:"checker",label:"CHECKER"},{id:"fixed",label:"ASTRO FIXED"},{id:"live",label:"ASTRO LIVE"}]
            ModeButton{
                required property var modelData
                objectName:panel.objectPrefix+"Mode_"+modelData.id;width:(panel.width-6)/4;height:24;textOnly:true;labelFontSize:9;bordered:panel.draftOnly
                labelText:modelData.label;selected:panel.mode===modelData.id
                onTriggered:{panel.mode=modelData.id;if(["random","checker"].includes(panel.mode)&&!panel.draftOnly){panel.doc.setSkyGuide(panel.mode);panel.notice=panel.mode==="random"?"RANDOM GUIDE":"CHECKERBOARD GUIDE";}}
            }
        }
    }
    Row{
        width:parent.width;height:23;spacing:3;visible:["fixed","live"].includes(panel.mode)
        GohuText{width:30;height:parent.height;text:"LAT";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(20,(parent.width-78)/2);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"LatitudeFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            TextInput{id:lat;objectName:panel.objectPrefix+"Latitude";anchors.fill:parent;anchors.margins:3;text:String(panel.current?.lat??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter}
        }
        GohuText{width:33;height:parent.height;text:"LON";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(20,(parent.width-78)/2);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"LongitudeFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            TextInput{id:lon;objectName:panel.objectPrefix+"Longitude";anchors.fill:parent;anchors.margins:3;text:String(panel.current?.lon??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter}
        }
    }
    Row{
        width:parent.width;height:23;spacing:3;visible:panel.mode==="fixed"
        GohuText{width:30;height:parent.height;text:"UTC";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        Item{
            width:Math.max(0,parent.width-33);height:parent.height
            Rectangle{objectName:panel.objectPrefix+"UtcFrame";anchors.fill:parent;color:Colors.black;border.color:Colors.orange;border.width:1}
            TextInput{id:utcField;objectName:panel.objectPrefix+"Utc";anchors.fill:parent;anchors.margins:3;text:panel.current?.utc??new Date().toISOString().slice(0,19);color:Colors.white;font.pixelSize:10;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter;maximumLength:19}
        }
    }
    Row{
        width:parent.width;height:24;spacing:2;visible:!panel.draftOnly&&["fixed","live"].includes(panel.mode)
        GohuText{width:Math.max(0,parent.width-86);height:parent.height;text:panel.mode==="fixed"?"PIN SELECTED UTC":"UPDATE EVERY MINUTE";font.pixelSize:9;color:Colors.white;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        ModeButton{objectName:"soulSkyGuideApply";width:84;height:24;textOnly:true;labelText:"APPLY";labelFontSize:10
            onTriggered:{
                const value=panel.draftGuide();
                if(!value||!panel.doc.setSkyGuide(value.mode,value.lat,value.lon,value.utc))panel.notice="INVALID OBSERVER";
                else panel.notice="LOCAL ASTROTERM GUIDE // "+(panel.mode==="fixed"?"FIXED UTC":"LIVE UTC");
            }
        }
    }
    GohuText{width:parent.width;height:18;text:panel.notice||"PREVIEW ONLY • NO LOCATION AUTO-DETECTION";font.pixelSize:9;color:Colors.white;elide:Text.ElideRight}
}
