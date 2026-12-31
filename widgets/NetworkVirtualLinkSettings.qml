import QtQuick
import "../components"

// Shared form for exact IP Tunnel and VLAN link settings; independent
// property adapters and validation, one existing saved profile transaction.
Column{
    id:root
    property var profile:null
    property var draft:({})
    property var parentChoices:[]
    property bool admitted:true
    property bool creating:false
    signal changed(var patch)
    spacing:5
    readonly property bool tunnel:profile?.type==="ip-tunnel"
    readonly property bool vlan:profile?.type==="vlan"
    readonly property var fields:profile?.link?.editableFields??[]
    function option(k,fallback=""){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(profile?.link?.[k]??fallback)}
    function editable(k){return admitted&&fields.includes(k)}
    function patch(k,v){const out={};out[k]=v;changed(out)}
    function uint(v,max){return /^\d+$/.test(String(v))&&Number.isSafeInteger(Number(v))&&Number(v)<=max?Number(v):null}
    function ifName(v){return !v||/^[A-Za-z0-9_.-]{1,15}$/.test(v)&&v!=="."&&v!==".."}
    readonly property var baseModes:[{id:1,label:"IPIP"},{id:2,label:"GRE"},{id:3,label:"SIT"},{id:4,label:"ISATAP"},{id:5,label:"VTI"},{id:6,label:"IP6IP6"},{id:7,label:"IPIP6"},{id:8,label:"IP6GRE"},{id:9,label:"VTI6"}]
    readonly property int mode:Number(option("mode",0))
    readonly property var modes:baseModes.some(m=>m.id===mode)?baseModes:baseModes.concat([{id:mode,label:mode===10?"GRETAP // saved":mode===11?"IP6GRETAP // saved":"Unknown // preserved"}])
    readonly property bool v6:[6,7,8,9,11].includes(mode)
    readonly property bool keyed:[2,5,8,9,10,11].includes(mode)
    readonly property var vlanParents:["802-3-ethernet","bond","bridge","team","vlan","macsec","dummy","veth","802-11-wireless"]
    readonly property var tunnelParents:vlanParents.concat(["infiniband","ip-tunnel","wireguard","tun","pppoe","gsm","cdma","bluetooth","loopback","ppp","modem"])
    function plausibleIp(v){return v6?String(v).includes(":")&&/^[0-9a-fA-F:.]+$/.test(v):/^\d{1,3}(\.\d{1,3}){3}$/.test(v)&&v.split(".").every(n=>Number(n)<=255)}
    function keyValid(v){return !v||keyed&&/^\d{1,10}$/.test(v)&&Number(v)<=4294967295}
    function chooseMode(m){if(m===mode||!baseModes.some(r=>r.id===m))return;
        const next={mode:m};if(![2,5,8,9].includes(m)){if(option("inputKey"))next.inputKey="";if(option("outputKey"))next.outputKey=""}
        changed(next)}
    readonly property var clonePolicies:[{id:"",label:"Default"},{id:"preserve",label:"Preserve"},{id:"permanent",label:"Permanent"},{id:"random",label:"Random"},{id:"stable",label:"Stable"},{id:"custom",label:"Custom MAC"}]
    property bool cloneCustom:false
    onProfileChanged:cloneCustom=false
    readonly property string cloneValue:String(option("clonedMac"))
    readonly property string clonePolicy:cloneCustom||!clonePolicies.some(r=>r.id===cloneValue)?"custom":cloneValue
    function macValid(v){return /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(v)&&!(parseInt(v.slice(0,2),16)&1)&&v!=="00:00:00:00:00:00"}
    readonly property bool valid:(!tunnel&&!vlan)||ifName(option("interfaceName"))&&Object.values(draft??{}).every(v=>v!==null)
        &&(!tunnel||(option("local")===""||plausibleIp(option("local")))&&plausibleIp(option("remote"))&&keyValid(option("inputKey"))&&keyValid(option("outputKey")))
        &&(!vlan||!creating||!!option("parent"))&&(!vlan||clonePolicy!=="custom"||macValid(cloneValue))
    Field{objectName:"networkVirtualInterface";width:parent.width;caption:root.vlan?"VLAN INTERFACE NAME":"DEVICE NAME";value:String(root.option("interfaceName"));maxLength:15;editable:root.editable("interfaceName");onEdited:v=>root.patch("interfaceName",v)}
    NetworkVirtualParentCombo{objectName:"networkVirtualParent";width:parent.width;profile:root.profile;choices:root.parentChoices;currentParent:String(root.option("parent"));compatibleTypes:root.vlan?root.vlanParents:root.tunnelParents;allowEmpty:!root.creating||!root.vlan;admitted:root.editable("parent");caption:root.vlan?"PARENT INTERFACE":"PARENT DEVICE";onChosen:values=>root.changed(values)}
    Column{visible:root.tunnel;width:parent.width;spacing:5
        NetworkHashText{width:parent.width;text:"MODE";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkTunnelMode";width:parent.width;height:28;implicitWidth:width;model:root.modes;textRole:"label";enabled:root.editable("mode");currentIndex:root.modes.findIndex(m=>m.id===root.mode);onActivated:i=>root.chooseMode(root.modes[i].id)}
        Field{objectName:"networkTunnelLocal";width:parent.width;caption:"LOCAL IP ("+(root.v6?"IPv6":"IPv4")+", OPTIONAL)";value:String(root.option("local"));editable:root.editable("local");onEdited:v=>root.patch("local",v.trim())}
        Field{objectName:"networkTunnelRemote";width:parent.width;caption:"REMOTE IP ("+(root.v6?"IPv6":"IPv4")+")";value:String(root.option("remote"));editable:root.editable("remote");onEdited:v=>root.patch("remote",v.trim())}
        Field{objectName:"networkTunnelInputKey";width:parent.width;caption:"INPUT KEY (UNSIGNED DECIMAL)";value:String(root.option("inputKey"));editable:root.editable("inputKey")&&root.keyed;maxLength:10;onEdited:v=>root.patch("inputKey",v.trim())}
        Field{objectName:"networkTunnelOutputKey";width:parent.width;caption:"OUTPUT KEY (UNSIGNED DECIMAL)";value:String(root.option("outputKey"));editable:root.editable("outputKey")&&root.keyed;maxLength:10;onEdited:v=>root.patch("outputKey",v.trim())}
        NetworkHashText{width:parent.width;visible:!root.keyed;text:"Keys apply only to GRE/VTI tunnel modes.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    }
    Column{visible:root.vlan;width:parent.width;spacing:5
        Field{objectName:"networkVlanId";width:parent.width;caption:"VLAN ID (0–4094)";value:String(root.option("id",0)??"");maxLength:4;editable:root.editable("id");onEdited:v=>root.patch("id",root.uint(v,4094))}
        NetworkHashText{width:parent.width;text:"CLONED MAC ADDRESS";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkVlanClonePolicy";width:parent.width;height:28;implicitWidth:width;model:root.clonePolicies;textRole:"label";enabled:root.editable("clonedMac");currentIndex:root.clonePolicies.findIndex(r=>r.id===root.clonePolicy);onActivated:i=>{const v=root.clonePolicies[i].id;root.cloneCustom=v==="custom";if(v!=="custom")root.patch("clonedMac",v)}}
        Field{objectName:"networkVlanCloneMac";visible:root.clonePolicy==="custom";width:parent.width;caption:"CUSTOM MAC";value:root.macValid(root.cloneValue)?root.cloneValue:"";maxLength:17;editable:root.editable("clonedMac");onEdited:v=>root.patch("clonedMac",v)}
    }
    Field{objectName:"networkVirtualMtu";width:parent.width;caption:"MTU (0 = AUTOMATIC)";value:String(root.option("mtu",0)??"");maxLength:5;editable:root.editable("mtu");onEdited:v=>root.patch("mtu",root.uint(v,65535))}
    Column{visible:root.vlan;width:parent.width;spacing:3
        NetworkHashText{width:parent.width;text:"FLAGS";font.pixelSize:10;color:Colors.cyan}
        Repeater{model:[{id:1,label:"Reorder headers"},{id:2,label:"GVRP"},{id:4,label:"Loose binding"},{id:8,label:"MVRP"}]
            StarCheckModeButton{required property var modelData;objectName:"networkVlanFlag_"+modelData.id;width:parent.width;height:28;bordered:true;labelText:modelData.label;selected:(Number(root.option("flags",0))&modelData.id)!==0;interactive:root.editable("flags");onTriggered:root.patch("flags",(Number(root.option("flags",0))^modelData.id)>>>0)}
        }
    }
    component Field:Column{
        id:field
        property string caption:""
        property string value:""
        property int maxLength:128
        property bool editable:true
        signal edited(string value)
        spacing:3
        NetworkHashText{width:parent.width;text:field.caption;color:Colors.cyan;font.pixelSize:10}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;maximumLength:field.maxLength;text:field.value;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;readOnly:!field.editable;Accessible.name:field.caption;onTextEdited:field.edited(text)}
        }
    }
}
