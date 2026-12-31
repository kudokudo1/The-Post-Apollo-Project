import QtQuick
import "../components"

// Real saved Ethernet profile draft. Password is transient and never enters
// the ordinary inventory/draft object; the parent transfers it only on Save.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property var devices:[]
    signal changed(var patch)
    signal passwordModified()
    spacing:5
    readonly property var fields:profile?.link?.editableFields??[]
    function option(k, fallback){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(profile?.link?.[k]??fallback)}
    function allows(k){return fields.includes(k)}
    function integer(v,min,max){return /^\d+$/.test(String(v))&&Number.isSafeInteger(Number(v))&&Number(v)>=min&&Number(v)<=max?Number(v):null}
    function mac(v){const s=String(v??"").toUpperCase();return /^[0-9A-F]{2}(:[0-9A-F]{2}){5}$/.test(s)?s:null}
    function unicast(v){const s=mac(v);return s&&!(parseInt(s.slice(0,2),16)&1)&&s!=="00:00:00:00:00:00"?s:null}
    readonly property var clonePolicies:[{id:"",label:"Default"},{id:"preserve",label:"Preserve"},{id:"permanent",label:"Permanent"},{id:"random",label:"Random"},{id:"stable",label:"Stable"},{id:"custom",label:"Custom MAC"}]
    property bool customCloneRequested:false
    property bool customMtuRequested:false
    property bool manualRequested:false
    property bool passwordTouched:false
    property bool clearPassword:false
    onProfileChanged:resetLocals()
    function resetLocals(){customCloneRequested=false;customMtuRequested=false;manualRequested=false;clearSecret()}
    function clearSecret(){if(passwordInput)passwordInput.text="";passwordTouched=false;clearPassword=false}
    function passwordDraft(){if(!passwordTouched)return {};return {wakePassword:clearPassword?"":mac(passwordInput.text)}}
    readonly property bool passwordPresent:passwordTouched?!clearPassword&&passwordInput.text.length>0:profile?.link?.wakePasswordConfigured===true
    readonly property int wakeFlags:Number(option("wakeOnLan",1))
    readonly property bool magic:(wakeFlags&64)!==0
    readonly property bool wakeValid:Number.isSafeInteger(wakeFlags)&&(wakeFlags===1||wakeFlags===32768||wakeFlags>=0&&(wakeFlags&~126)===0)
    readonly property var compatibleDevices:(devices??[]).filter(row=>row?.ready===true&&(!profile?.link?.macAddress||profile.link.macAddress===row.permanentMac)&&(!(profile?.link?.deviceDenyMacs??[]).length||!!row.permanentMac&&!profile.link.deviceDenyMacs.includes(row.permanentMac)))
    readonly property string interfaceName:String(option("interfaceName","")??"")
    readonly property var deviceChoices:{
        const list=[{id:"",label:"Any compatible device",path:"",permanentMac:""}].concat(compatibleDevices.map(row=>({id:row.name,label:row.name+(row.permanentMac?"  //  "+row.permanentMac:""),path:row.path,permanentMac:row.permanentMac??""})));
        if(interfaceName&&!list.some(d=>d.id===interfaceName))list.push({id:interfaceName,label:interfaceName+" // saved, unavailable",path:"",permanentMac:""});
        return list;
    }
    readonly property string cloneValue:String(option("clonedMac","")??"")
    readonly property string cloneChoice:customCloneRequested||!clonePolicies.some(p=>p.id===cloneValue)?"custom":cloneValue
    readonly property bool mtuCustom:customMtuRequested||Number(option("mtu",0))>0
    readonly property int speed:numberValue(option("speed",0))
    function numberValue(v){return typeof v==="number"?v:-1}
    readonly property string duplex:String(option("duplex","")??"")
    readonly property bool autoNegotiate:option("autoNegotiate",false)===true
    readonly property string negotiation:manualRequested?"manual":autoNegotiate?"auto":speed>0||duplex?"manual":"skip"
    readonly property bool linkChanged:["autoNegotiate","speed","duplex"].some(k=>Object.prototype.hasOwnProperty.call(draft??{},k))||manualRequested
    readonly property bool valid:!profile||(
        (!customCloneRequested||!!unicast(cloneValue))&&
        (!customMtuRequested||Number(option("mtu",0))>=68)&&
        (!linkChanged||(speed>=0&&speed<=1000000&&["","half","full"].includes(duplex)&&!!speed===!!duplex&&(negotiation!=="manual"||speed>0)))&&
        (!(Object.prototype.hasOwnProperty.call(draft??{},"wakeOnLan")||passwordTouched)||wakeValid&&(!passwordPresent||magic)&&(!passwordTouched||clearPassword||!!mac(passwordInput.text)))
    )
    function setWake(bit){
        if(!allows("wakeOnLan"))return;
        let n=bit===1||bit===32768?(wakeFlags===bit?0:bit):((wakeFlags===1||wakeFlags===32768?0:wakeFlags)^bit);
        changed({wakeOnLan:n});
    }
    NetworkHashText{width:parent.width;text:"DEVICE";color:Colors.cyan;font.pixelSize:10}
    SoulCanvasCombo{
        objectName:"networkEthernetDevice";width:parent.width;height:28;implicitWidth:width;model:root.deviceChoices;textRole:"label"
        currentIndex:root.deviceChoices.findIndex(row=>row.id===root.interfaceName);enabled:root.allows("interfaceName")
        onActivated:i=>{const d=root.deviceChoices[i];if(d.id&&!d.path)return;root.changed({interfaceName:d.id,devicePath:d.path,deviceMac:d.permanentMac})}
    }
    NetworkHashText{width:parent.width;visible:!root.allows("interfaceName");text:"Advanced device binding is read-only.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"CLONED MAC ADDRESS";color:Colors.cyan;font.pixelSize:10}
    SoulCanvasCombo{
        objectName:"networkEthernetClonePolicy";width:parent.width;height:28;implicitWidth:width;model:root.clonePolicies;textRole:"label"
        currentIndex:root.clonePolicies.findIndex(row=>row.id===root.cloneChoice);enabled:root.allows("clonedMac")
        onActivated:i=>{const v=root.clonePolicies[i].id;root.customCloneRequested=v==="custom";if(v!=="custom")root.changed({clonedMac:v});else if(!root.unicast(root.cloneValue))root.changed({clonedMac:null})}
    }
    EthernetField{
        objectName:"networkEthernetCloneMac";visible:root.cloneChoice==="custom";width:parent.width;caption:"CUSTOM MAC (six hex bytes)"
        value:root.unicast(root.cloneValue)??"";maximumLength:17;enabled:root.allows("clonedMac")
        onChanged:v=>root.changed({clonedMac:root.unicast(v)})
    }
    NetworkHashText{width:parent.width;text:"MTU";color:Colors.cyan;font.pixelSize:10}
    Row{
        width:parent.width;height:28;spacing:4
        ModeButton{objectName:"networkEthernetMtuAuto";width:(parent.width-4)/2;height:28;textOnly:true;bordered:true;labelText:"AUTO";selected:!root.mtuCustom;interactive:root.allows("mtu");onTriggered:{root.customMtuRequested=false;root.changed({mtu:0})}}
        ModeButton{objectName:"networkEthernetMtuCustom";width:(parent.width-4)/2;height:28;textOnly:true;bordered:true;labelText:"CUSTOM";selected:root.mtuCustom;interactive:root.allows("mtu");onTriggered:{root.customMtuRequested=true;if(Number(root.option("mtu",0))===0)root.changed({mtu:null})}}
    }
    EthernetField{objectName:"networkEthernetMtu";visible:root.mtuCustom;width:parent.width;caption:"MTU BYTES (68–65535)";value:String(root.option("mtu","")??"");maximumLength:5;enabled:root.allows("mtu");onChanged:v=>root.changed({mtu:root.integer(v,68,65535)})}
    NetworkHashText{width:parent.width;text:"WAKE ON LAN";color:Colors.cyan;font.pixelSize:10}
    Grid{
        width:parent.width;columns:width>=260?4:2;spacing:3
        Repeater{
            model:[{bit:1,name:"Default"},{bit:2,name:"PHY"},{bit:4,name:"Unicast"},{bit:8,name:"Multicast"},{bit:32768,name:"Ignore"},{bit:16,name:"Broadcast"},{bit:32,name:"ARP"},{bit:64,name:"Magic"}]
            ModeButton{
                required property var modelData
                objectName:"networkEthernetWake_"+modelData.bit
                width:(parent.width-parent.spacing*(parent.columns-1))/parent.columns;height:27;textOnly:true;bordered:true;labelFontSize:9
                selected:(root.wakeFlags&modelData.bit)!==0;labelText:(selected?"[✓] ":"[ ] ")+modelData.name
                interactive:root.allows("wakeOnLan");opacity:interactive?1:.4
                Accessible.name:modelData.name+" Wake on LAN"
                onTriggered:root.setWake(modelData.bit)
            }
        }
    }
    NetworkHashText{width:parent.width;text:"Default and Ignore are exclusive. Device support varies.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"WAKE ON LAN PASSWORD (SECUREON)";color:Colors.cyan;font.pixelSize:10}
    Rectangle{
        width:parent.width;height:28;color:Colors.black;border.width:1;border.color:passwordInput.activeFocus?Colors.magenta:Colors.cyan
        TextInput{
            id:passwordInput;objectName:"networkEthernetWakePassword";anchors.fill:parent;anchors.margins:4
            enabled:root.allows("wakePassword")&&root.magic;color:Colors.white;font.pixelSize:11;clip:true;maximumLength:17;echoMode:TextInput.Password
            Accessible.name:"New wake on LAN SecureOn password, six hexadecimal bytes"
            onTextEdited:{root.passwordTouched=true;root.clearPassword=false;root.passwordModified()}
        }
        NetworkHashText{anchors.fill:passwordInput;visible:passwordInput.text.length===0&&!passwordInput.activeFocus;color:Colors.cyan;font.pixelSize:9;text:root.passwordPresent?"Stored • enter replacement":"Optional • six hex bytes";verticalAlignment:Text.AlignVCenter}
    }
    ModeButton{
        objectName:"networkEthernetWakePasswordClear";width:parent.width;height:27;textOnly:true;bordered:true;labelText:root.clearPassword?"CLEAR ON SAVE":"CLEAR STORED PASSWORD";selected:root.clearPassword
        interactive:root.allows("wakePassword")&&(root.passwordPresent||root.clearPassword)
        opacity:interactive?1:.4
        onTriggered:{passwordInput.text="";root.passwordTouched=!root.clearPassword;root.clearPassword=!root.clearPassword;root.passwordModified()}
    }
    NetworkHashText{width:parent.width;visible:root.passwordPresent&&!root.magic;text:"Clear stored password before disabling Magic.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"LINK NEGOTIATION";color:Colors.cyan;font.pixelSize:10}
    SoulCanvasCombo{
        objectName:"networkEthernetNegotiation";width:parent.width;height:28;implicitWidth:width
        model:[{id:"skip",label:"Ignore link configuration"},{id:"auto",label:"Auto negotiate"},{id:"manual",label:"Manual"}];textRole:"label"
        currentIndex:root.negotiation==="skip"?0:root.negotiation==="auto"?1:2;enabled:root.allows("autoNegotiate")
        onActivated:i=>{root.manualRequested=i===2;if(i!==2)root.changed({autoNegotiate:i===1,speed:0,duplex:""});else root.changed({autoNegotiate:false})}
    }
    EthernetField{objectName:"networkEthernetSpeed";width:parent.width;caption:"SPEED (Mb/s; 0 = unrestricted)";value:root.speed<0?"":String(root.speed);maximumLength:7;
        enabled:root.allows("speed")&&root.negotiation!=="skip";onChanged:v=>root.changed({speed:root.integer(v,0,1000000)})}
    NetworkHashText{width:parent.width;text:"DUPLEX";color:Colors.cyan;font.pixelSize:10}
    SoulCanvasCombo{
        objectName:"networkEthernetDuplex";width:parent.width;height:28;implicitWidth:width
        model:[{id:"",label:"Automatic"},{id:"half",label:"Half"},{id:"full",label:"Full"}];textRole:"label"
        currentIndex:root.duplex==="half"?1:root.duplex==="full"?2:0;enabled:root.allows("duplex")&&root.negotiation!=="skip"
        onActivated:i=>root.changed({duplex:["","half","full"][i]})
    }
    NetworkHashText{width:parent.width;visible:!root.valid;text:"Complete valid Ethernet settings before saving.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}

    component EthernetField: Column{
        id:field
        property string caption:""
        property string value:""
        property alias maximumLength:entry.maximumLength
        onValueChanged:if(entry&&!entry.activeFocus)entry.text=value
        signal changed(string v)
        spacing:2
        NetworkHashText{width:parent.width;text:field.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Rectangle{width:parent.width;height:27;color:Colors.black;border.width:1;border.color:entry.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:entry;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;Accessible.name:field.caption
                Component.onCompleted:text=field.value;onTextEdited:field.changed(text)}
        }
    }
}
