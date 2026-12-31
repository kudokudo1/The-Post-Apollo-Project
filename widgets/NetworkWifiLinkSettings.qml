import QtQuick
import "../components"

// Source-owned Wi-Fi profile settings. Every edit is a local draft patch,
// never a radio, scan, authentication or connection command.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property var devices:[]
    property bool admitted:false
    signal edited(string key,var value)
    spacing:5
    function value(key,fallback){return Object.prototype.hasOwnProperty.call(draft,key)?draft[key]:profile?.link?.[key]??fallback}
    function canEdit(key){return admitted&&profile?.link?.editableFields?.includes(key)===true}
    function macValid(v){return typeof v==="string"&&/^(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$/.test(v)&&v.toUpperCase()!=="00:00:00:00:00:00"&&(parseInt(v.slice(0,2),16)&1)===0}
    function ssidBytes(v){
        if(typeof v!=="string"||/[\x00-\x1f\x7f-\x9f\u200b-\u200f\u202a-\u202e\u2060-\u206f]/.test(v))return -1;
        try{return encodeURIComponent(v).replace(/%[a-fA-F0-9]{2}/g,"x").length;}catch(_){return -1;}
    }
    function unsigned(v,max){return typeof v==="number"&&Number.isInteger(v)&&v>=0&&v<=max}
    function normalizedMac(v){return macValid(v)?v.toUpperCase():v}
    readonly property var bands:profile?.link?.bandChannels??{}
    readonly property var modeItems:[{id:"infrastructure",label:"Infrastructure (client)"},{id:"adhoc",label:"Ad-hoc"},{id:"ap",label:"Hotspot (AP)"},{id:"mesh",label:"Mesh"}]
    readonly property var bandItems:[{id:"",label:"Automatic"}].concat(Object.keys(bands).map(b=>({id:b,label:b==="bg"?"2.4 GHz":b==="a"?"5 GHz":b})))
    readonly property string band:value("band","")??""
    readonly property var channelItems:[{id:0,label:"Automatic"}].concat((bands[band]??[]).map(n=>({id:n,label:String(n)})))
    readonly property var managedDevices:devices.filter(d=>(d.managed??d.ready)===true&&typeof d.name==="string")
    readonly property string boundInterface:value("interfaceName","")??""
    readonly property string boundMac:value("macAddress","")??""
    readonly property var deviceItems:[{id:"",label:"Any compatible Wi-Fi adapter"}].concat(managedDevices.map(d=>({id:d.name,label:d.name+(d.permanentMac?" // "+d.permanentMac:""),mac:d.permanentMac??""})))
    readonly property string deviceSelection:boundInterface?boundInterface:boundMac?"__existing":""
    readonly property var cloneItems:[{id:"",label:"Automatic (system default)"},{id:"preserve",label:"Preserve"},{id:"permanent",label:"Permanent"},{id:"random",label:"Random"},{id:"stable",label:"Stable"},{id:"stable-ssid",label:"Stable per SSID"},{id:"__manual",label:"Manual MAC"}]
    property bool manualClonedMac:false
    readonly property var clonedMac:value("clonedMac","")
    readonly property string profileIdentity:(profile?.id??"")+"/"+(profile?.version??"")
    onProfileIdentityChanged:manualClonedMac=false
    readonly property string cloneSelection:manualClonedMac||macValid(clonedMac)?"__manual":clonedMac??"__manual"
    readonly property bool valid:(!("ssid" in draft)||(ssidBytes(draft.ssid)>=1&&ssidBytes(draft.ssid)<=32))
        &&(!("bssid" in draft)||draft.bssid===""||macValid(draft.bssid))
        &&(!("clonedMac" in draft)||(draft.clonedMac===""||cloneItems.some(r=>r.id===draft.clonedMac&&r.id!=="__manual")||macValid(draft.clonedMac)))
        &&(!("mode" in draft||"bssid" in draft)||value("mode","infrastructure")==="infrastructure"||!value("bssid",""))
        &&(!("channel" in draft||"band" in draft)||(value("channel",0)===0||(bands[band]??[]).includes(value("channel",0))))
        &&(!("mtu" in draft)||unsigned(draft.mtu,65535))
    function choices(rows,selected,caption){return rows.some(r=>r.id===selected)?rows:rows.concat([{id:selected,label:caption||("Saved // "+String(selected))}])}
    component Choice:Column{
        id:choice
        property string caption:""
        property var rows:[]
        property var selectedValue:null
        signal chosen(var value)
        spacing:2
        NetworkHashText{width:parent.width;text:choice.caption;font.pixelSize:9;color:Colors.cyan}
        SoulCanvasCombo{objectName:choice.objectName+"Combo";width:parent.width;height:27;implicitWidth:Math.max(1,choice.width);implicitHeight:27;model:choice.rows;textRole:"label";currentIndex:choice.rows.findIndex(r=>r.id===choice.selectedValue);enabled:choice.enabled;onActivated:i=>choice.chosen(choice.rows[i].id)}
    }
    component Field:Column{
        id:f
        property string caption:""
        property var modelValue:""
        property int limit:64
        property bool numeric:false
        signal edit(string value)
        spacing:2
        NetworkHashText{width:parent.width;text:f.caption;font.pixelSize:9;color:Colors.cyan}
        Rectangle{
            width:parent.width;height:27;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:input;objectName:f.objectName+"Input";anchors.fill:parent;anchors.margins:4;verticalAlignment:TextInput.AlignVCenter;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:f.limit;inputMethodHints:f.numeric?Qt.ImhDigitsOnly:Qt.ImhNone;Accessible.name:f.caption;text:String(f.modelValue??"");onTextEdited:f.edit(text)}
        }
    }
    Field{objectName:"networkWifiSsid";width:parent.width;caption:"SSID (1–32 UTF-8 bytes)";modelValue:root.value("ssid","");limit:32;enabled:root.canEdit("ssid");onEdit:v=>root.edited("ssid",v)}
    NetworkHashText{width:parent.width;visible:!!root.profile&&!root.profile.link?.ssidEditable;text:"NON-TEXT SSID // PRESERVED; USE ADVANCED EDITOR";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
    Choice{objectName:"networkWifiMode";width:parent.width;caption:"MODE";selectedValue:root.value("mode","infrastructure");rows:root.choices(root.modeItems,selectedValue);enabled:root.canEdit("mode");onChosen:v=>{if(root.modeItems.some(r=>r.id===v))root.edited("mode",v)}}
    Choice{objectName:"networkWifiBand";width:parent.width;caption:"BAND";selectedValue:root.band;rows:root.choices(root.bandItems,selectedValue);enabled:root.canEdit("band");onChosen:v=>{if(!root.bandItems.some(r=>r.id===v))return;root.edited("band",v);if(!(root.bands[v]??[]).includes(root.value("channel",0)))root.edited("channel",0)}}
    Choice{objectName:"networkWifiChannel";width:parent.width;caption:"CHANNEL";selectedValue:root.value("channel",0);rows:root.choices(root.channelItems,selectedValue);enabled:root.canEdit("channel")&&!!root.band&&root.channelItems.length>1;onChosen:v=>{if(root.channelItems.some(r=>r.id===v))root.edited("channel",v)}}
    Field{objectName:"networkWifiBssid";width:parent.width;caption:"BSSID (client only; blank = any)";modelValue:root.value("bssid","");limit:17;enabled:root.canEdit("bssid")&&(root.value("mode","infrastructure")==="infrastructure"||!!root.value("bssid",""));onEdit:v=>root.edited("bssid",root.normalizedMac(v))}
    Choice{objectName:"networkWifiDevice";width:parent.width;caption:"DEVICE";selectedValue:root.deviceSelection;rows:root.choices(root.deviceItems,selectedValue,"Saved binding // "+(root.boundInterface||root.boundMac));enabled:root.canEdit("interfaceName");onChosen:v=>{const row=root.deviceItems.find(r=>r.id===v);if(!row)return;root.edited("interfaceName",row.id);root.edited("macAddress",row.mac??"")}}
    Choice{objectName:"networkWifiClonedMac";width:parent.width;caption:"CLONED MAC ADDRESS";selectedValue:root.cloneSelection;rows:root.choices(root.cloneItems,selectedValue);enabled:root.canEdit("clonedMac");onChosen:v=>{if(!root.cloneItems.some(r=>r.id===v))return;root.manualClonedMac=v==="__manual";if(root.manualClonedMac){if(!root.macValid(root.clonedMac))root.edited("clonedMac",null)}else root.edited("clonedMac",v)}}
    Field{objectName:"networkWifiManualMac";visible:root.cloneSelection==="__manual";width:parent.width;caption:"MANUAL MAC";modelValue:root.clonedMac;limit:17;enabled:root.canEdit("clonedMac");onEdit:v=>root.edited("clonedMac",root.normalizedMac(v))}
    Field{objectName:"networkWifiMtu";width:parent.width;caption:"MTU (0 = automatic)";modelValue:root.value("mtu",0);limit:5;numeric:true;enabled:root.canEdit("mtu");onEdit:v=>root.edited("mtu",/^\d+$/.test(v)&&Number(v)<=65535?Number(v):null)}
    NetworkSettingsModeButton{width:parent.width;height:28;objectName:"networkWifiMtuAutomatic";textOnly:true;bordered:true;labelText:"AUTOMATIC MTU";selected:root.value("mtu",0)===0;interactive:root.canEdit("mtu");onTriggered:root.edited("mtu",0)}
    NetworkSettingsModeButton{width:parent.width;height:28;objectName:"networkProfileHidden";textOnly:true;bordered:true;labelText:root.value("hidden",false)?"[✓] Hidden network":"[ ] Hidden network";selected:root.value("hidden",false);interactive:root.canEdit("hidden");onTriggered:root.edited("hidden",!root.value("hidden",false))}
    NetworkHashText{width:parent.width;visible:!root.valid;text:"REVIEW INVALID WI-FI SETTINGS BEFORE SAVE";color:Colors.red;font.pixelSize:9;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"Saved for the next connection. NetworkManager validates the profile; actual driver and regulatory availability depend on the adapter and location.";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
}
