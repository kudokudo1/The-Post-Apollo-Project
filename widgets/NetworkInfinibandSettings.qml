import QtQuick
import "../components"

// Native saved-profile draft only. No link activation or hardware changes.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property var devices:[]
    property bool admitted:true
    signal changed(var patch)
    spacing:5
    readonly property var fields:profile?.link?.editableFields??[]
    function option(k,fallback){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(profile?.link?.[k]??fallback)}
    function allows(k){return admitted&&fields.includes(k)}
    function validMac(a){return /^(?:[0-9A-F]{2}:){19}[0-9A-F]{2}$/.test(String(a??"").toUpperCase())}
    function sameGuid(a,b){return validMac(a)&&validMac(b)&&String(a).toUpperCase().split(":").slice(-8).join(":")===String(b).toUpperCase().split(":").slice(-8).join(":")}
    readonly property var modeRows:[{id:"datagram",label:"Datagram"},{id:"connected",label:"Connected"}]
    readonly property string mode:String(option("transportMode","datagram"))
    readonly property string name:String(option("interfaceName","")??"")
    readonly property string pin:String(option("deviceMac",profile?.link?.macAddress??"")??"")
    readonly property var compatible:(devices??[]).filter(d=>d?.type==="infiniband"&&d.ready===true&&validMac(d.permanentMac)&&typeof d.name==="string")
    readonly property var choiceRows:{
        const rows=[{id:"",label:"Any compatible device",path:"",mac:""}].concat(compatible.map(d=>({id:d.name,label:d.name+" // "+d.permanentMac,path:d.path,mac:d.permanentMac})));
        if(name&&!rows.some(d=>d.id===name&&(!pin||sameGuid(d.mac,pin))))rows.push({id:name,label:name+" // SAVED / UNAVAILABLE",path:"",mac:pin});
        else if(!name&&pin&&!rows.some(d=>sameGuid(d.mac,pin)))rows.push({id:"__saved",label:"SAVED DEVICE // "+pin,path:"",mac:pin});
        return rows;
    }
    readonly property int deviceIndex:name?choiceRows.findIndex(d=>d.id===name&&(!pin||sameGuid(d.mac,pin))):pin?choiceRows.findIndex(d=>sameGuid(d.mac,pin)):0
    readonly property var mtu:option("mtu",0)
    readonly property bool valid:!profile||(!Object.prototype.hasOwnProperty.call(draft,"mtu")||Number.isInteger(mtu)&&mtu>=0&&mtu<=65520)
    function editMtu(s){const n=/^\d+$/.test(String(s))?Number(s):-1;changed({mtu:Number.isInteger(n)&&n>=0&&n<=65520?n:null})}
    function stepMtu(amount){const n=Number.isInteger(mtu)?mtu:0;changed({mtu:Math.max(0,Math.min(65520,n+amount))})}

    NetworkHashText{width:parent.width;text:"TRANSPORT MODE";font.pixelSize:10;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkInfinibandTransport";width:parent.width;height:28;implicitWidth:width;model:root.modeRows;textRole:"label";currentIndex:root.modeRows.findIndex(x=>x.id===root.mode);enabled:root.allows("transportMode");onActivated:i=>root.changed({transportMode:root.modeRows[i].id})}
    NetworkHashText{width:parent.width;text:"DEVICE";font.pixelSize:10;color:Colors.cyan}
    SoulCanvasCombo{
        objectName:"networkInfinibandDevice";width:parent.width;height:28;implicitWidth:width;model:root.choiceRows;textRole:"label";currentIndex:root.deviceIndex;enabled:root.allows("interfaceName")
        onActivated:i=>{const d=root.choiceRows[i];if(d.id&&!d.path)return;root.changed({interfaceName:d.id,devicePath:d.path,deviceMac:d.mac})}
    }
    NetworkHashText{width:parent.width;visible:!root.allows("interfaceName")&&!!root.profile;text:"ADVANCED PARTITION OR DEVICE BINDING IS READ ONLY";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;visible:!!root.profile&&root.compatible.length===0;text:"NO COMPATIBLE MANAGED INFINIBAND DEVICE OBSERVED";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"MTU // BYTES (0 = AUTOMATIC)";font.pixelSize:10;color:Colors.cyan}
    Row{
        width:parent.width;height:30;spacing:4
        Rectangle{width:Math.max(40,parent.width-68);height:parent.height;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:input;objectName:"networkInfinibandMtu";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;clip:true;selectByMouse:true;maximumLength:5;inputMethodHints:Qt.ImhDigitsOnly;readOnly:!root.allows("mtu");text:root.mtu===null?"":String(root.mtu);Accessible.name:"InfiniBand MTU bytes";onTextEdited:root.editMtu(text)}
        }
        ResizeButton{objectName:"networkInfinibandMtuDown";width:30;height:30;available:root.allows("mtu")&&root.mtu!==0;direction:"down";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Decrease InfiniBand MTU by one byte";onResizeRequested:root.stepMtu(-1)}
        ResizeButton{objectName:"networkInfinibandMtuUp";width:30;height:30;available:root.allows("mtu")&&root.mtu!==65520;direction:"up";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Increase InfiniBand MTU by one byte";onResizeRequested:root.stepMtu(1)}
    }
    NetworkHashText{width:parent.width;text:root.valid?"SAVED FOR NEXT CONNECTION // HARDWARE LIMITS STILL APPLY":"MTU MUST BE 0 THROUGH 65520 BYTES";font.pixelSize:9;color:root.valid?Colors.cyan:Colors.red;wrapMode:Text.Wrap}
}

