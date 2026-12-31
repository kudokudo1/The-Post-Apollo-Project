import QtQuick
import "../components"

// Direct NetworkManager PPP property controls, shared profile Save is writer.
Column{
    id:root
    property var profile:null
    property var draft:({})
    signal changed(var patch)
    spacing:5
    property int rememberedInterval:30
    property int rememberedFailure:3
    property bool remembered128:false
    property bool rememberedStateful:false
    readonly property bool echoEnabled:Number(option("lcp-echo-interval",0))>0
    function resetEcho(){rememberedInterval=Number(profile?.ppp?.fields?.["lcp-echo-interval"]??0)||30;rememberedFailure=Number(profile?.ppp?.fields?.["lcp-echo-failure"]??0)||3}
    onProfileChanged:{resetEcho();remembered128=!!profile?.ppp?.fields?.["require-mppe-128"];rememberedStateful=!!profile?.ppp?.fields?.["mppe-stateful"]}
    function toggleMppe(){
        if(option("require-mppe")){remembered128=!!option("require-mppe-128");rememberedStateful=!!option("mppe-stateful");changed({"require-mppe":false,"require-mppe-128":false,"mppe-stateful":false})}
        else changed({"require-mppe":true,"require-mppe-128":remembered128,"mppe-stateful":rememberedStateful})
    }
    function toggleEcho(){
        if(echoEnabled){rememberedInterval=Number(option("lcp-echo-interval",0))||30;rememberedFailure=Number(option("lcp-echo-failure",0));changed({"lcp-echo-interval":0,"lcp-echo-failure":0})}
        else changed({"lcp-echo-interval":rememberedInterval,"lcp-echo-failure":rememberedFailure})
    }
    readonly property bool supported:profile?.ppp?.applicable===true
    function option(key,fallback=false){return Object.prototype.hasOwnProperty.call(draft??{},key)?draft[key]:(profile?.ppp?.fields?.[key]??fallback)}
    function patch(key,value){const out={};out[key]=value;changed(out)}
    readonly property bool valid:!supported||Object.values(draft??{}).every(v=>v!==null)&&(!option("lcp-echo-failure",0)||option("lcp-echo-interval",0)>0)&&(!option("require-mppe-128")||option("require-mppe"))
    NetworkHashText{width:parent.width;text:"AUTHENTICATION";font.pixelSize:10;color:Colors.cyan}
    NetworkHashText{width:parent.width;text:"Allowed Methods";font.pixelSize:10;color:Colors.cyan}
    Repeater{model:[{key:"refuse-eap",label:"EAP"},{key:"refuse-pap",label:"PAP"},{key:"refuse-chap",label:"CHAP"},{key:"refuse-mschap",label:"MSCHAP"},{key:"refuse-mschapv2",label:"MSCHAPv2"}]
        StarCheckModeButton{required property var modelData;width:parent.width;height:27;objectName:"networkPpp_"+modelData.key;bordered:true;labelText:modelData.label;selected:!root.option(modelData.key);interactive:root.supported;onTriggered:root.patch(modelData.key,selected)}
    }
    NetworkHashText{width:parent.width;text:"COMPRESSION";font.pixelSize:10;color:Colors.cyan}
    StarCheckModeButton{objectName:"networkPpp_require-mppe";width:parent.width;height:27;bordered:true;labelText:"Use point-to-point encryption (MPPE)";labelFontSize:9;selected:root.option("require-mppe");interactive:root.supported;onTriggered:root.toggleMppe()}
    StarCheckModeButton{objectName:"networkPpp_require-mppe-128";x:14;width:parent.width-x;height:27;bordered:true;labelText:"Require 128-bit encryption";selected:root.option("require-mppe-128");interactive:root.supported&&root.option("require-mppe");onTriggered:root.patch("require-mppe-128",!selected)}
    StarCheckModeButton{objectName:"networkPpp_mppe-stateful";x:14;width:parent.width-x;height:27;bordered:true;labelText:"Use stateful MPPE";selected:root.option("mppe-stateful");interactive:root.supported&&root.option("require-mppe");onTriggered:root.patch("mppe-stateful",!selected)}
    Repeater{model:[{key:"nobsdcomp",label:"Allow BSD data compression"},{key:"nodeflate",label:"Allow Deflate data compression"},{key:"no-vj-comp",label:"Use TCP header compression"}]
        StarCheckModeButton{required property var modelData;width:parent.width;height:27;objectName:"networkPpp_"+modelData.key;bordered:true;labelText:modelData.label;selected:!root.option(modelData.key);interactive:root.supported;onTriggered:root.patch(modelData.key,selected)}
    }
    NetworkHashText{width:parent.width;text:"ECHO";font.pixelSize:10;color:Colors.cyan}
    StarCheckModeButton{objectName:"networkPppEcho";width:parent.width;height:27;bordered:true;labelText:"Send PPP echo packets";selected:root.echoEnabled;interactive:root.supported;onTriggered:root.toggleEcho()}
    Repeater{model:[{key:"lcp-echo-interval",label:"LCP echo interval (seconds)",max:4294967295},{key:"lcp-echo-failure",label:"LCP echo failure count",max:4294967295}]
        Column{required property var modelData;width:parent.width;spacing:3;visible:root.echoEnabled
            NetworkHashText{width:parent.width;text:modelData.label;font.pixelSize:10;color:Colors.cyan}
            Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:number.activeFocus?Colors.magenta:Colors.cyan
                TextInput{id:number;objectName:"networkPpp_"+modelData.key;anchors.fill:parent;anchors.margins:4;text:String(root.option(modelData.key,0)??"");color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:10;readOnly:!root.supported;Accessible.name:modelData.label;onTextEdited:root.patch(modelData.key,/^\d+$/.test(text)&&Number(text)<=modelData.max&&(modelData.key!=="mru"||Number(text)===0||Number(text)>=128)?Number(text):null)}
            }
        }
    }
}
