import QtQuick
import "../components"

// Existing saved PPPoE profile; no automatic connection or secret retrieval.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property var devices:[]
    signal changed(var patch)
    signal passwordModified()
    spacing:5
    readonly property bool supported:profile?.dsl?.applicable===true
    property bool parentWanted:false
    property bool passwordTouched:false
    property bool showPassword:false
    function option(key,fallback=""){return Object.prototype.hasOwnProperty.call(draft??{},key)?draft[key]:(profile?.dsl?.[key]??fallback)}
    readonly property string parentName:String(option("parent"))
    readonly property var parentChoices:{
        const rows=[{id:"",label:"Select parent interface",path:""}].concat((devices??[]).filter(r=>r?.ready===true).map(r=>({id:r.name,label:r.name,path:r.path})));
        if(parentName&&!rows.some(r=>r.id===parentName))rows.push({id:parentName,label:parentName+" // saved, unavailable",path:""});return rows
    }
    readonly property bool valid:!supported||(!parentWanted||!!parentName)&&String(option("username")).trim().length>0
        &&(!option("interfaceName")||/^[A-Za-z0-9_.-]{1,15}$/.test(option("interfaceName"))&&option("interfaceName")!=="."&&option("interfaceName")!=="..")
        &&(!passwordTouched||password.text.length>0)
    function clearSecret(){password.text="";passwordTouched=false;showPassword=false}
    function passwordDraft(){return passwordTouched?{password:password.text}:{}}
    function reset(){parentWanted=!!profile?.dsl?.parent;clearSecret()}
    onProfileChanged:reset()
    onVisibleChanged:if(!visible)showPassword=false
    Component.onCompleted:reset()
    NetworkHashText{visible:!root.supported;width:parent.width;text:"PPPoE SETTINGS UNAVAILABLE";font.pixelSize:10;color:Colors.cyan}
    StarCheckModeButton{objectName:"networkDslParentOverride";width:parent.width;height:28;bordered:true;labelText:"Parent Interface";selected:root.parentWanted;interactive:root.supported&&root.profile.dsl.parentEditable;
        onTriggered:{root.parentWanted=!root.parentWanted;if(!root.parentWanted)root.changed({parent:"",parentPath:""});else root.changed({parent:root.parentName,parentPath:""})}}
    SoulCanvasCombo{objectName:"networkDslParentCombo";width:parent.width;height:28;implicitWidth:width;model:root.parentChoices;textRole:"label";currentIndex:root.parentChoices.findIndex(r=>r.id===root.parentName);enabled:root.supported&&root.parentWanted&&root.profile.dsl.parentEditable;
        onActivated:i=>{const r=root.parentChoices[i];if(!r.id||!r.path)return;root.changed({parent:r.id,parentPath:r.path})}}
    Field{objectName:"networkDslInterface";width:parent.width;caption:"PPP INTERFACE";value:String(root.option("interfaceName"));maxLength:15;editable:root.supported&&root.profile.dsl.interfaceEditable;onEdited:v=>root.changed({interfaceName:v})}
    NetworkHashText{width:parent.width;text:root.parentWanted?"Configured connection interface name":"Without parent override, this is the activation interface.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    Field{objectName:"networkDslUsername";width:parent.width;caption:"USERNAME";value:String(root.option("username"));editable:root.supported;onEdited:v=>root.changed({username:v})}
    Field{objectName:"networkDslService";width:parent.width;caption:"SERVICE";value:String(root.option("service"));editable:root.supported;onEdited:v=>root.changed({service:v})}
    NetworkHashText{width:parent.width;text:"PASSWORD";font.pixelSize:10;color:Colors.cyan}
    Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
        TextInput{id:password;objectName:"networkDslPassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:1024;echoMode:root.showPassword?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";enabled:root.supported&&root.profile.dsl.passwordEditable;Accessible.name:"Replacement PPPoE password";onTextEdited:{root.passwordTouched=true;root.passwordModified()}}
        NetworkHashText{anchors.fill:password;visible:password.text.length===0&&!password.activeFocus;color:Colors.cyan;font.pixelSize:9;text:root.profile?.dsl?.passwordEditable?"Replacement only // saved password not read":"Externally managed password preserved";verticalAlignment:Text.AlignVCenter}
    }
    StarCheckModeButton{objectName:"networkDslShowPassword";width:parent.width;height:28;bordered:true;labelText:"Show Password";selected:root.showPassword;interactive:root.supported&&root.profile.dsl.passwordEditable;onTriggered:root.showPassword=!root.showPassword}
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
