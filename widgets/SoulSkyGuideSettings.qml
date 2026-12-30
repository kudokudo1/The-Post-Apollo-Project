import QtQuick
import "../components"

Column{
    id:panel
    required property var doc
    spacing:3
    property string mode:doc?.selectedBoard?.skyGuide?.mode??"random"
    property string notice:""
    readonly property var current:doc?.selectedBoard?.skyGuide??null
    Connections{target:panel.doc;function onSelectedIdChanged(){panel.mode=panel.current?.mode??"random";lat.text=String(panel.current?.lat??0);lon.text=String(panel.current?.lon??0);panel.notice="";}}
    GohuText{width:parent.width;text:"TRANSPARENCY SKY // ACTIVE CANVAS";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
    Row{
        width:parent.width;height:24;spacing:2
        Repeater{
            model:[{id:"random",label:"RANDOM"},{id:"fixed",label:"ASTRO FIXED"},{id:"live",label:"ASTRO LIVE"}]
            ModeButton{
                required property var modelData
                objectName:"soulSkyGuideMode_"+modelData.id;width:(panel.width-4)/3;height:24;textOnly:true;labelFontSize:9
                labelText:modelData.label;selected:panel.mode===modelData.id
                onTriggered:{panel.mode=modelData.id;if(panel.mode==="random"){panel.doc.setSkyGuide("random");panel.notice="RANDOM GUIDE";}}
            }
        }
    }
    Row{
        width:parent.width;height:23;spacing:3;visible:panel.mode!=="random"
        GohuText{width:30;height:parent.height;text:"LAT";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        TextInput{id:lat;objectName:"soulSkyGuideLatitude";width:Math.max(20,(parent.width-78)/2);height:parent.height;text:String(panel.current?.lat??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter
            Rectangle{anchors.fill:parent;z:-1;color:Colors.black;border.color:Colors.orange;border.width:1}}
        GohuText{width:33;height:parent.height;text:"LON";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        TextInput{id:lon;objectName:"soulSkyGuideLongitude";width:Math.max(20,(parent.width-78)/2);height:parent.height;text:String(panel.current?.lon??0);color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;verticalAlignment:TextInput.AlignVCenter
            Rectangle{anchors.fill:parent;z:-1;color:Colors.black;border.color:Colors.orange;border.width:1}}
    }
    Row{
        width:parent.width;height:24;spacing:2;visible:panel.mode!=="random"
        GohuText{width:Math.max(0,parent.width-86);height:parent.height;text:panel.mode==="fixed"?"PIN CURRENT UTC":"UPDATE EVERY MINUTE";font.pixelSize:9;color:Colors.white;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        ModeButton{objectName:"soulSkyGuideApply";width:84;height:24;textOnly:true;labelText:"APPLY";labelFontSize:10
            onTriggered:{
                const a=Number(lat.text),b=Number(lon.text);
                if(!lat.text.trim()||!lon.text.trim()||!panel.doc.setSkyGuide(panel.mode,a,b,new Date().toISOString().slice(0,19)))panel.notice="INVALID OBSERVER";
                else panel.notice="LOCAL ASTROTERM GUIDE // "+(panel.mode==="fixed"?"FIXED UTC":"LIVE UTC");
            }
        }
    }
    GohuText{width:parent.width;height:18;text:panel.notice||"PREVIEW ONLY • NO LOCATION AUTO-DETECTION";font.pixelSize:9;color:Colors.white;elide:Text.ElideRight}
}
