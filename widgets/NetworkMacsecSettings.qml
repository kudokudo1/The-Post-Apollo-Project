import QtQuick
import "../components"

// Exact saved MACsec profile. CAK is write-only and UI-owned until Save.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property var parentChoices:[]
    property bool otherDraftDirty:false
    property bool creating:false
    property bool newEap:false
    signal changed(var patch)
    signal passwordModified()
    signal chooseEap()
    spacing:5
    readonly property var record:profile?.macsec??null
    readonly property bool supported:record?.applicable===true&&record?.editable===true
    property bool passwordTouched:false
    property bool showPassword:false
    function option(k,fallback){return Object.prototype.hasOwnProperty.call(draft??{},k)?draft[k]:(record?.[k]??fallback)}
    readonly property int mode:newEap?1:Number(option("mode",0))
    readonly property bool replacing:record?.mode===1&&mode===0
    readonly property bool valid:!supported||(/^[A-Za-z0-9_.-]{1,15}$/.test(option("interfaceName",""))&&option("interfaceName","")!=="."&&option("interfaceName","")!==".."&&Number.isInteger(option("port",1))&&option("port",1)>=1&&option("port",1)<=65534
        &&(!creating||!!option("parent",""))&&(mode!==0||/^(?:[0-9a-fA-F]{2}){1,32}$/.test(option("ckn","")))&&(!creating||mode!==0||passwordTouched)&&(!passwordTouched||/^[0-9a-fA-F]{32}$/.test(cak.text))&&(!replacing||passwordTouched&&draft.confirmReplaceSecurity===true))
    function clearSecret(){cak.text="";passwordTouched=false;showPassword=false}
    function passwordDraft(){return passwordTouched?{cak:cak.text}:{}}
    onProfileChanged:clearSecret()
    onVisibleChanged:if(!visible){if(!creating)clearSecret();else showPassword=false}
    NetworkHashText{visible:!root.supported;width:parent.width;text:"ADVANCED MACSEC SETTINGS REQUIRE ADVANCED EDITOR // EXISTING PROFILE PRESERVED";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    Field{objectName:"networkMacsecName";width:parent.width;caption:"DEVICE NAME";value:String(root.option("interfaceName",""));maxLength:15;editable:root.record?.linkEditable!==false;onEdited:v=>root.changed({interfaceName:v})}
    NetworkVirtualParentCombo{
        objectName:"networkMacsecParent";width:parent.width;profile:root.profile;choices:root.parentChoices;currentParent:String(root.option("parent",""));compatibleTypes:["802-3-ethernet","vlan","bond","bridge","team"];allowEmpty:false;admitted:root.supported&&root.record?.linkEditable!==false
        onChosen:patch=>root.changed(patch)
    }
    NetworkHashText{width:parent.width;text:"KEYS";font.pixelSize:10;color:Colors.magenta}
    NetworkHashText{width:parent.width;text:"MODE";font.pixelSize:9;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkMacsecModeCombo";width:parent.width;height:28;implicitWidth:width;model:[{id:0,label:"PSK"},{id:1,label:"EAP"}];textRole:"label";currentIndex:root.mode===0?0:1;enabled:root.supported&&root.record?.modeEditable===true&&!root.otherDraftDirty
        onActivated:i=>{if(i===root.mode)return;if(i===1){root.chooseEap();}else root.changed({mode:0,confirmReplaceSecurity:true});}}
    NetworkHashText{visible:root.otherDraftDirty&&!root.replacing;width:parent.width;text:"SAVE OR DISCARD OTHER PROFILE CHANGES BEFORE CHANGING KEY MODE";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{visible:root.replacing;width:parent.width;text:"REPLACING 802.1X WITH PSK // ENTER NEW CAK AND CKN; SAVE EXPLICITLY";font.pixelSize:10;color:Colors.yellow;wrapMode:Text.Wrap}
    NetworkHashText{visible:root.mode===1;width:parent.width;text:"EAP KEYS ARE CONFIGURED IN THE 802.1X TAB.";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    Column{visible:root.mode===0;width:parent.width;spacing:5
        NetworkHashText{width:parent.width;text:"CAK (32 HEX CHARACTERS)";font.pixelSize:10;color:Colors.cyan}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:cak.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:cak;objectName:"networkMacsecCak";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;maximumLength:32;echoMode:root.showPassword?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0;inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText;selectByMouse:false;enabled:root.supported&&root.record?.cakEditable===true;Accessible.name:"Replacement MACsec CAK";onTextEdited:{root.passwordTouched=true;root.passwordModified()}}
            NetworkHashText{anchors.fill:cak;visible:!cak.text&&!cak.activeFocus;color:Colors.cyan;font.pixelSize:9;text:root.record?.cakEditable?(root.creating?"Enter new CAK":"Replacement only // saved key never read"):"Externally managed key preserved";verticalAlignment:Text.AlignVCenter}
        }
        StarCheckModeButton{objectName:"networkMacsecShowCak";width:parent.width;height:28;bordered:true;labelText:"Show CAK";selected:root.showPassword;interactive:root.supported&&root.record?.cakEditable===true;onTriggered:root.showPassword=!root.showPassword}
        Field{objectName:"networkMacsecCkn";width:parent.width;caption:"CKN (2–64 EVEN HEX CHARACTERS)";value:String(root.option("ckn",""));maxLength:64;onEdited:v=>root.changed({ckn:v})}
    }
    NetworkHashText{width:parent.width;text:"PARAMETERS";font.pixelSize:10;color:Colors.magenta}
    NetworkHashText{width:parent.width;text:"VALIDATION";font.pixelSize:9;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkMacsecValidationCombo";width:parent.width;height:28;implicitWidth:width;model:[{id:0,label:"Disabled"},{id:1,label:"Check"},{id:2,label:"Strict"}];textRole:"label";currentIndex:Number(root.option("validation",2));enabled:root.supported;onActivated:i=>root.changed({validation:i})}
    Field{objectName:"networkMacsecSciPort";width:parent.width;caption:"SCI PORT (1–65534)";value:String(root.option("port",1)??"");maxLength:5;onEdited:v=>root.changed({port:/^\d{1,5}$/.test(v)?Number(v):null})}
    StarCheckModeButton{objectName:"networkMacsecEncrypt";width:parent.width;height:28;bordered:true;labelText:"Encrypt";selected:root.option("encrypt",true)===true;interactive:root.supported;onTriggered:root.changed({encrypt:!selected})}
    component Field:Column{
        id:f
        property string caption:""
        property string value:""
        property int maxLength:128
        property bool editable:true
        signal edited(string value)
        spacing:3
        NetworkHashText{width:parent.width;text:f.caption;font.pixelSize:9;color:Colors.cyan}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:input;objectName:f.objectName+"Input";anchors.fill:parent;anchors.margins:4;text:f.value;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:f.maxLength;readOnly:!root.supported||!f.editable;Accessible.name:f.caption;onTextEdited:f.edited(text)}
        }
    }
}
