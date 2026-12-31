import QtQuick
import "../components"

Column {
    id:root
    property var profile:null
    property var draft:({})
    property bool admitted:true
    required property var owner
    property var devices:[]
    property bool parentDirty:false
    signal changed(var patch)
    spacing:5
    readonly property var fields:profile?.link?.editableFields??[]
    function option(k,fallback){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(profile?.link?.[k]??fallback)}
    function allows(k){return admitted&&fields.includes(k)}
    function integer(s,maximum){return /^\d+$/.test(String(s))&&Number.isSafeInteger(Number(s))&&Number(s)<=maximum?Number(s):null}
    function interfaceValid(s){return /^(?!\.{1,2}$)[A-Za-z0-9_.-]{1,15}$/.test(String(s))}
    function primaryAllowed(mode){return ["active-backup","balance-tlb","balance-alb"].includes(mode)}
    function arpAllowed(mode){return ["balance-rr","active-backup","balance-xor","broadcast"].includes(mode)}
    readonly property var modes:[{id:"balance-rr",label:"Round-robin"},{id:"active-backup",label:"Active backup"},{id:"balance-xor",label:"XOR"},{id:"broadcast",label:"Broadcast"},{id:"802.3ad",label:"802.3ad (LACP)"},{id:"balance-tlb",label:"Adaptive transmit load balancing"},{id:"balance-alb",label:"Adaptive load balancing"}]
    readonly property var monitorModes:[{id:"mii",label:"MII (recommended)"},{id:"arp",label:"ARP"}]
    readonly property string mode:String(option("mode","balance-rr"))
    readonly property string monitor:String(option("monitoring","mii"))
    readonly property var freq:option("frequency",100)
    readonly property var up:option("upDelay",0)
    readonly property var down:option("downDelay",0)
    readonly property var targets:option("arpTargets",[])
    readonly property string primary:String(option("primary",""))
    function targetList(s){return String(s).trim().split(/[ ,]+/).filter(x=>x.length)}
    function targetValid(v){if(!Array.isArray(v)||v.length<1||v.length>16||new Set(v).size!==v.length)return false;return v.every(x=>{const parts=x.split(".");return parts.length===4&&parts.every(p=>/^(0|[1-9]\d{0,2})$/.test(p)&&Number(p)<=255)&&!(Number(parts[0])>=224&&Number(parts[0])<=239)&&x!=="0.0.0.0"&&x!=="255.255.255.255"})}
    readonly property bool monitorEdited:["monitoring","frequency","upDelay","downDelay","arpTargets"].some(k=>Object.prototype.hasOwnProperty.call(draft,k))
    readonly property bool valid:!profile||(
        (!Object.prototype.hasOwnProperty.call(draft,"interfaceName")||interfaceValid(draft.interfaceName))
        &&(!Object.prototype.hasOwnProperty.call(draft,"mtu")||integer(draft.mtu,65535)!==null)
        &&(!Object.prototype.hasOwnProperty.call(draft,"primary")||!primary||primaryAllowed(mode)&&interfaceValid(primary))
        &&(monitor!=="arp"||arpAllowed(mode))
        &&(!monitorEdited||(monitor==="arp"?integer(freq,2147483647)!==null&&freq>0&&targetValid(targets):integer(freq,2147483647)!==null&&integer(up,2147483647)!==null&&integer(down,2147483647)!==null&&((freq>0&&up%freq===0&&down%freq===0)||(!up&&!down)))))
    function chooseMonitor(next){if(next===monitor)return;if(next==="arp"){if(!arpAllowed(mode))return;changed({monitoring:"arp",frequency:1000,upDelay:0,downDelay:0,arpTargets:[]})}else changed({monitoring:"mii",frequency:100,upDelay:0,downDelay:0,arpTargets:[]})}
    function chooseMode(next){if(next===mode)return;let patch={mode:next};if(monitor==="arp"&&!arpAllowed(next))Object.assign(patch,{monitoring:"mii",frequency:100,upDelay:0,downDelay:0,arpTargets:[]});if(primary&&!primaryAllowed(next))patch.primary="";changed(patch)}
    NetworkHashText{width:parent.width;text:"INTERFACE NAME";font.pixelSize:10;color:Colors.cyan}
    BondField{objectName:"networkBondInterface";width:parent.width;fieldValue:root.option("interfaceName","");canEdit:root.allows("interfaceName");caption:"Bond interface name";limit:15;onEdited:v=>root.changed({interfaceName:v})}
    NetworkControllerMembers{width:parent.width;owner:root.owner;profile:root.profile;devices:root.devices;admitted:root.admitted;parentDirty:root.parentDirty}
    NetworkHashText{width:parent.width;text:"MODE";font.pixelSize:10;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkBondMode";width:parent.width;height:28;implicitWidth:width;model:root.modes;textRole:"label";currentIndex:root.modes.findIndex(x=>x.id===root.mode);enabled:root.allows("mode");onActivated:i=>root.chooseMode(root.modes[i].id)}
    NetworkHashText{width:parent.width;text:"LINK MONITORING";font.pixelSize:10;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkBondMonitor";width:parent.width;height:28;implicitWidth:width;model:root.arpAllowed(root.mode)?root.monitorModes:root.monitorModes.slice(0,1);textRole:"label";currentIndex:root.monitor==="arp"?1:0;enabled:root.allows("monitoring");onActivated:i=>root.chooseMonitor(i===1?"arp":"mii")}
    BondNumber{objectName:"networkBondFrequency";width:parent.width;caption:"MONITORING FREQUENCY";unit:"ms";value:root.freq;maxValue:2147483647;canEdit:root.allows("frequency");onEditedNumber:v=>root.changed({frequency:v})}
    Column{width:parent.width;spacing:4;visible:root.monitor==="mii"
        BondNumber{objectName:"networkBondUpDelay";width:parent.width;caption:"LINK UP DELAY";unit:"ms";value:root.up;maxValue:2147483647;canEdit:root.allows("upDelay");onEditedNumber:v=>root.changed({upDelay:v})}
        BondNumber{objectName:"networkBondDownDelay";width:parent.width;caption:"LINK DOWN DELAY";unit:"ms";value:root.down;maxValue:2147483647;canEdit:root.allows("downDelay");onEditedNumber:v=>root.changed({downDelay:v})}
    }
    Column{width:parent.width;spacing:4;visible:root.monitor==="arp"
        NetworkHashText{width:parent.width;text:"ARP TARGETS";font.pixelSize:10;color:Colors.cyan}
        BondField{objectName:"networkBondArpTargets";width:parent.width;caption:"Comma-separated IPv4 ARP targets";fieldValue:(root.targets??[]).join(", ");limit:256;canEdit:root.allows("arpTargets");onEdited:v=>root.changed({arpTargets:root.targetList(v)})}
    }
    Column{width:parent.width;spacing:4;visible:root.primaryAllowed(root.mode)
        NetworkHashText{width:parent.width;text:"PRIMARY";font.pixelSize:10;color:Colors.cyan}
        BondField{objectName:"networkBondPrimary";width:parent.width;caption:"Primary interface, blank for default";fieldValue:root.primary;limit:15;canEdit:root.allows("primary");onEdited:v=>root.changed({primary:v})}
    }
    BondNumber{objectName:"networkBondMtu";width:parent.width;caption:"MTU (0 = AUTOMATIC)";unit:"bytes";value:root.option("mtu",0);maxValue:65535;canEdit:root.allows("mtu");onEditedNumber:v=>root.changed({mtu:v})}
    NetworkHashText{width:parent.width;visible:(root.profile?.link?.advancedOptions??[]).length>0;text:"OTHER NATIVE OPTIONS PRESERVED // "+(root.profile?.link?.advancedOptions??[]).join(", ");font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:root.valid?"SAVED FOR NEXT CONNECTION // NO LIVE REAPPLY":"CHECK INTERFACE NAME, MONITOR VALUES, TARGETS AND DELAY MULTIPLES";font.pixelSize:9;color:root.valid?Colors.cyan:Colors.red;wrapMode:Text.Wrap}
    component BondField: Rectangle {
        id:f
        property string caption:""
        property var fieldValue:""
        property int limit:128
        property bool canEdit:true
        signal edited(string v)
        function syncDisplay(){input.text=String(fieldValue??"")}
        onFieldValueChanged:if(!input.activeFocus)syncDisplay()
        Component.onCompleted:syncDisplay()
        height:29;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
        ApolloTextInput{id:input;objectName:f.objectName+"Input";anchors.fill:parent;anchors.margins:4;verticalAlignment:TextInput.AlignVCenter;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:f.limit;readOnly:!f.canEdit;Accessible.name:f.caption;onTextEdited:f.edited(text);onActiveFocusChanged:if(!activeFocus)f.syncDisplay()}
    }
    component BondNumber: Column {
        id:n;spacing:3
        property string caption:""
        property string unit:""
        property var value:0
        property int maxValue:65535
        property bool canEdit:true
        signal editedNumber(var v)
        function step(delta){editedNumber(Math.max(0,Math.min(maxValue,(Number.isInteger(value)?value:0)+delta)));numericField.syncDisplay()}
        NetworkHashText{width:parent.width;text:n.caption;font.pixelSize:10;color:Colors.cyan}
        Row{width:parent.width;height:29;spacing:3
            BondField{id:numericField;objectName:n.objectName;width:Math.max(35,parent.width-64-unitText.implicitWidth-12);height:parent.height;caption:n.caption;fieldValue:n.value===null?"":n.value;canEdit:n.canEdit;limit:10;onEdited:v=>n.editedNumber(root.integer(v,n.maxValue))}
            ResizeButton{objectName:n.objectName+"Down";width:28;height:parent.height;available:n.canEdit&&n.value!==0;direction:"down";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Decrease "+n.caption;onResizeRequested:n.step(-1)}
            ResizeButton{objectName:n.objectName+"Up";width:28;height:parent.height;available:n.canEdit&&n.value!==n.maxValue;direction:"up";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Increase "+n.caption;onResizeRequested:n.step(1)}
            NetworkHashText{id:unitText;width:implicitWidth;height:parent.height;verticalAlignment:Text.AlignVCenter;text:n.unit;color:Colors.white;font.pixelSize:9}
        }
    }
}

