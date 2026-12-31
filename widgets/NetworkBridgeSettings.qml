import QtQuick
import "../components"

Column{
    id:root
    property var profile:null
    property var draft:({})
    required property var owner
    property var devices:[]
    property bool admitted:false
    property bool parentDirty:false
    signal changed(var patch)
    spacing:4
    function option(key,fallback){return Object.prototype.hasOwnProperty.call(draft,key)?draft[key]:(profile?.link?.[key]??fallback)}
    function allows(key){return admitted&&!!profile&&(profile.link?.editableFields??[]).includes(key)}
    function range(key){return profile?.link?.ranges?.[key]??[0,0]}
    function setValue(key,value){let p={};p[key]=value;changed(p)}
    readonly property bool stp:option("stp",true)===true
    readonly property bool valid:!profile||Object.keys(draft).every(k=>k==="interfaceName"?typeof draft[k]==="string"&&/^[A-Za-z0-9_.:@-]{1,15}$/.test(draft[k])&&![".",".."].includes(draft[k]):["multicastSnooping","stp"].includes(k)?typeof draft[k]==="boolean":Number.isInteger(draft[k])&&draft[k]>=range(k)[0]&&draft[k]<=range(k)[1])
    NetworkHashText{width:parent.width;text:"INTERFACE NAME";font.pixelSize:10;color:Colors.cyan}
    Rectangle{width:parent.width;height:27;color:Colors.black;border.width:1;border.color:interfaceInput.activeFocus?Colors.magenta:Colors.cyan
        ApolloTextInput{id:interfaceInput;objectName:"networkBridgeInterface";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true;maximumLength:15;readOnly:!root.allows("interfaceName");text:root.option("interfaceName","");onTextEdited:root.setValue("interfaceName",text)}
    }
    NetworkControllerMembers{objectName:"networkBridgeMembers";width:parent.width;owner:root.owner;profile:root.profile;devices:root.devices;admitted:root.admitted;parentDirty:root.parentDirty}
    NumberStep{width:parent.width;field:"ageingTime";caption:"AGEING TIME // SECONDS"}
    StarCheckModeButton{objectName:"networkBridgeMulticastSnooping";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"ENABLE IGMP SNOOPING";labelFontSize:10;selected:root.option("multicastSnooping",true);interactive:root.allows("multicastSnooping");onTriggered:root.setValue("multicastSnooping",!selected)}
    StarCheckModeButton{objectName:"networkBridgeStp";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"ENABLE STP (SPANNING TREE PROTOCOL)";labelFontSize:9;selected:root.stp;interactive:root.allows("stp");onTriggered:root.setValue("stp",!selected)}
    NumberStep{width:parent.width;field:"priority";caption:"PRIORITY";protocolEnabled:root.stp}
    NumberStep{width:parent.width;field:"forwardDelay";caption:"FORWARD DELAY // SECONDS";protocolEnabled:root.stp}
    NumberStep{width:parent.width;field:"helloTime";caption:"HELLO TIME // SECONDS";protocolEnabled:root.stp}
    NumberStep{width:parent.width;field:"maxAge";caption:"MAX AGE // SECONDS";protocolEnabled:root.stp}
    NumberStep{width:parent.width;field:"groupForwardMask";caption:"GROUP FORWARD MASK"}
    NetworkHashText{width:parent.width;text:root.valid?"SAVED FOR NEXT CONNECTION // NATIVE BRIDGE VALIDATION APPLIES":"CHECK BRIDGE INTERFACE OR NUMERIC RANGE";font.pixelSize:9;color:root.valid?Colors.cyan:Colors.red;wrapMode:Text.Wrap}
    component NumberStep:Column{
        id:step
        required property string field
        required property string caption
        property bool protocolEnabled:true
        readonly property var limits:root.range(field)
        readonly property var current:root.option(field,0)
        readonly property bool available:protocolEnabled&&root.allows(field)
        spacing:2;opacity:available?1:.45
        function adjust(n){if(!available)return;root.setValue(field,Math.max(limits[0],Math.min(limits[1],(Number.isInteger(current)?current:limits[0])+n)))}
        NetworkHashText{width:parent.width;text:step.caption;font.pixelSize:10;color:Colors.cyan}
        Row{width:parent.width;height:27;spacing:3
            Rectangle{width:Math.max(30,parent.width-60-6);height:parent.height;color:Colors.black;border.width:1;border.color:numberInput.activeFocus?Colors.magenta:Colors.cyan
                ApolloTextInput{id:numberInput;objectName:"networkBridge_"+step.field;anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true;maximumLength:7;inputMethodHints:Qt.ImhDigitsOnly;readOnly:!step.available;text:step.current===null?"":String(step.current);onTextEdited:{const n=/^\d+$/.test(text)?Number(text):null;root.setValue(step.field,n!==null&&n>=step.limits[0]&&n<=step.limits[1]?n:null)}}
            }
            ResizeButton{objectName:"networkBridge_"+step.field+"Down";width:30;height:27;available:step.available&&step.current!==step.limits[0];direction:"down";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onResizeRequested:step.adjust(-1)}
            ResizeButton{objectName:"networkBridge_"+step.field+"Up";width:30;height:27;available:step.available&&step.current!==step.limits[1];direction:"up";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onResizeRequested:step.adjust(1)}
        }
    }
}
