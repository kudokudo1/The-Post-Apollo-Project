import QtQuick
import "../components"

// Fedora Mobile page groups, typed GSM/CDMA-specific property surface.
// Only newly entered secrets may leave the local editor on explicit Save.
Column{
    id:root
    property var profile:null
    property var draft:({})
    property var devices:[]
    property var providers:[]
    property bool creating:false
    property bool admitted:true
    signal changed(var patch)
    signal replaced(var replacement)
    signal passwordModified()
    spacing:5
    property bool showPasswords:false
    property bool passwordTouched:false
    property bool pinTouched:false
    readonly property bool secretTouched:passwordTouched||pinTouched
    readonly property bool supported:creating||profile?.mobile?.applicable===true
    readonly property string technology:creating?(draft.technology??profile?.mobile?.technology??"gsm"):(profile?.mobile?.technology??"gsm")
    readonly property bool gsm:technology==="gsm"
    function option(k,fallback=""){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(creating&&draft.technology&&draft.technology!==profile?.mobile?.technology?fallback:(profile?.mobile?.[k]??fallback))}
    function patch(k,v){const out={};out[k]=v;changed(out)}
    function clearSecret(){password.text="";pin.text="";passwordTouched=false;pinTouched=false;showPasswords=false}
    function passwordDraft(){const d={};if(passwordTouched)d.password=password.text;if(pinTouched)d.pin=pin.text;return d}
    function reset(){clearSecret();countryIndex=0}
    onProfileChanged:reset()
    onVisibleChanged:if(!visible)showPasswords=false
    property int countryIndex:0
    readonly property var countryRows:[{id:"",label:"Select country",plans:[]}].concat(providers??[])
    readonly property var planRows:[{label:"Select provider / data plan",apn:""}].concat(countryRows[countryIndex]?.plans??[])
    readonly property var modemRows:{
        const rows=[{id:"",label:"Any compatible modem",path:""}],compatible=(devices??[]).filter(d=>d.ready===true&&d.gsm===true&&!!d.deviceId);
        for(const d of compatible)if(compatible.filter(x=>x.deviceId===d.deviceId).length===1)rows.push({id:d.deviceId,label:d.name,path:d.path});
        const saved=String(option("deviceId"));if(saved&&!rows.some(r=>r.id===saved))rows.push({id:saved,label:"Saved modem // unavailable",path:""});
        return rows
    }
    readonly property bool passwordEditable:creating||profile?.mobile?.passwordEditable===true
    readonly property bool pinEditable:gsm&&(creating||profile?.mobile?.pinEditable===true)
    readonly property bool valid:!supported||((gsm||String(option("number","#777")).trim().length>0)
        &&(!gsm||(!option("apn")||/^[A-Za-z0-9.-]{1,100}$/.test(option("apn")))&&(!option("networkId")||/^\d{5,6}$/.test(option("networkId"))))
        &&(!passwordTouched||password.text.length>0)&&(!pinTouched||/^\d{4,8}$/.test(pin.text)))
    function selectTechnology(k){
        if(!creating||k===technology)return;clearSecret();countryIndex=0;
        replaced(k==="gsm"?{technology:k,autoConfig:true}:{technology:k,number:"#777"});
    }
    Column{visible:root.creating;width:parent.width;spacing:4
        NetworkHashText{width:parent.width;text:"MOBILE TECHNOLOGY";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkMobileTechnology";width:parent.width;height:28;implicitWidth:width;model:[{id:"gsm",label:"GSM / UMTS / LTE / 5G"},{id:"cdma",label:"CDMA / EVDO"}];textRole:"label";currentIndex:root.gsm?0:1;enabled:root.admitted;onActivated:i=>root.selectTechnology(i===0?"gsm":"cdma")}
    }
    NetworkHashText{width:parent.width;text:"BASIC // "+(root.gsm?"GSM / LTE / 5G":"CDMA");font.pixelSize:10;color:Colors.cyan}
    Field{objectName:"networkMobileNumber";width:parent.width;caption:root.gsm?"NUMBER (LEGACY, NOT USED)":"NUMBER";value:String(root.option("number",root.gsm?"":"#777"));editable:root.supported&&root.admitted&&!root.gsm;onEdited:v=>root.patch("number",v)}
    Field{objectName:"networkMobileUsername";width:parent.width;caption:"USERNAME";value:String(root.option("username"));editable:root.supported&&root.admitted;onEdited:v=>root.patch("username",v)}
    NetworkHashText{width:parent.width;text:"PASSWORD";font.pixelSize:10;color:Colors.cyan}
    Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
        TextInput{id:password;objectName:"networkMobilePassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:1024;echoMode:root.showPasswords?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";enabled:root.admitted&&root.passwordEditable;Accessible.name:"Replacement mobile password";onTextEdited:{root.passwordTouched=true;root.passwordModified()}}
        NetworkHashText{anchors.fill:password;visible:password.text.length===0&&!password.activeFocus;font.pixelSize:9;color:Colors.cyan;text:root.passwordEditable?"Saved password not read // replacement only":"Externally managed password preserved";verticalAlignment:Text.AlignVCenter}
    }
    Column{visible:root.gsm;width:parent.width;spacing:5
        NetworkHashText{width:parent.width;text:"ADVANCED";font.pixelSize:10;color:Colors.cyan}
        StarCheckModeButton{objectName:"networkMobileAutoConfig";width:parent.width;height:28;bordered:true;labelText:"Automatic provider APN";selected:root.option("autoConfig",root.creating);interactive:root.supported&&root.admitted;onTriggered:root.patch("autoConfig",!selected)}
        Field{objectName:"networkMobileApn";width:parent.width;caption:"APN";value:String(root.option("apn"));editable:root.supported&&root.admitted;onEdited:v=>root.changed({apn:v.trim(),autoConfig:false})}
        NetworkHashText{width:parent.width;visible:root.option("autoConfig",root.creating);text:"Automatic provider settings use the registered network's local database.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        NetworkHashText{width:parent.width;visible:root.providers.length===0;text:"Local provider catalog unavailable // APN can be entered manually.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Column{visible:root.providers.length>0;width:parent.width;spacing:4
            NetworkHashText{width:parent.width;text:"PROVIDER / DATA PLAN";font.pixelSize:10;color:Colors.cyan}
            SoulCanvasCombo{objectName:"networkMobileCountry";width:parent.width;height:28;implicitWidth:width;model:root.countryRows;textRole:"label";enabled:root.admitted;currentIndex:root.countryIndex;onActivated:i=>root.countryIndex=i}
            SoulCanvasCombo{objectName:"networkMobileProvider";width:parent.width;height:28;implicitWidth:width;model:root.planRows;textRole:"label";enabled:root.admitted&&root.countryIndex>0;currentIndex:0;onActivated:i=>{const r=root.planRows[i];if(r?.apn)root.changed({apn:r.apn,autoConfig:false})}}
        }
        Field{objectName:"networkMobileNetworkId";width:parent.width;caption:"NETWORK ID (MCC/MNC)";value:String(root.option("networkId"));editable:root.supported&&root.admitted;maxLength:6;onEdited:v=>root.patch("networkId",v)}
        StarCheckModeButton{objectName:"networkMobileRoaming";width:parent.width;height:28;bordered:true;labelText:"Allow roaming if home network is unavailable";labelFontSize:9;selected:root.option("allowRoaming",true);interactive:root.supported&&root.admitted;onTriggered:root.patch("allowRoaming",!selected)}
        NetworkHashText{width:parent.width;text:"SIM PIN";font.pixelSize:10;color:Colors.cyan}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:pin.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:pin;objectName:"networkMobilePin";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:8;echoMode:root.showPasswords?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";enabled:root.admitted&&root.pinEditable;Accessible.name:"Replacement SIM PIN";onTextEdited:{root.pinTouched=true;root.passwordModified()}}
            NetworkHashText{anchors.fill:pin;visible:pin.text.length===0&&!pin.activeFocus;font.pixelSize:9;color:Colors.cyan;text:root.pinEditable?"Saved PIN not read // replacement only":"Externally managed PIN preserved";verticalAlignment:Text.AlignVCenter}
        }
        NetworkHashText{width:parent.width;text:"MODEM";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkMobileModem";width:parent.width;height:28;implicitWidth:width;model:root.modemRows;textRole:"label";enabled:root.admitted&&root.supported;currentIndex:root.modemRows.findIndex(r=>r.id===root.option("deviceId"));onActivated:i=>{const r=root.modemRows[i];if(r.id&&!r.path)return;root.changed({deviceId:r.id,devicePath:r.path})}}
        NetworkHashText{width:parent.width;visible:root.profile?.mobile?.simConstrained===true;text:"Existing SIM/operator/device UID restrictions are preserved.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    }
    StarCheckModeButton{objectName:"networkMobileShowPasswords";width:parent.width;height:28;bordered:true;labelText:"Show passwords";selected:root.showPasswords;interactive:root.admitted&&(root.passwordEditable||root.pinEditable);onTriggered:root.showPasswords=!root.showPasswords}
    component Field:Column{
        id:field
        property string caption:""
        property string value:""
        property int maxLength:512
        property bool editable:true
        signal edited(string value)
        spacing:3
        NetworkHashText{width:parent.width;text:field.caption;font.pixelSize:10;color:Colors.cyan}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;text:field.value;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:field.maxLength;readOnly:!field.editable;Accessible.name:field.caption;onTextEdited:field.edited(text)}
        }
    }
}
