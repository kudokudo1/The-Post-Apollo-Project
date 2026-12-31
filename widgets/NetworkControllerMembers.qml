import QtQuick
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy

// Shared Bridge / Bond controller ports. This transaction edits one exact
// inactive member separately; never saves the parent draft or activates it.
Column{
    id:root
    required property var owner
    property var profile:null
    property var devices:[]
    property bool admitted:false
    property bool parentDirty:false
    property var selectedMember:null
    property var selectedDevice:null
    property string operation:""
    property string memberName:""
    property string memberMtu:"0"
    property bool confirmedDetach:false
    readonly property var members:profile?.members??[]
    readonly property bool ready:admitted&&!parentDirty&&!!profile&&!profile.active&&!owner.busy&&!owner.outcomeUnknown
    readonly property bool selectedExact:members.some(r=>r.editable===true&&ReadPolicy.exactProfileReceipt(r,selectedMember))
    readonly property var availableDevices:devices.filter(d=>d.ready===true&&d.active===false&&/^(?:[0-9A-F]{2}:){5}[0-9A-F]{2}$/i.test(d.permanentMac??"")&&!members.some(r=>r.interfaceName===d.name))
    readonly property int chosenDevice:availableDevices.findIndex(d=>d.path===selectedDevice?.path&&d.name===selectedDevice?.name&&d.permanentMac===selectedDevice?.permanentMac)
    readonly property bool validDraft:memberName.trim()===memberName&&memberName.length>0&&memberName.length<=128&&/^\d+$/.test(memberMtu)&&Number(memberMtu)<=65535
    spacing:4
    function cancel(){operation="";confirmedDetach=false;selectedDevice=null;memberName="";memberMtu="0";}
    function openAdd(){if(!ready||!availableDevices.length)return;cancel();operation="add";selectedDevice=availableDevices[0];memberName=selectedDevice.name+" port";}
    function openEdit(){if(!ready||!selectedExact)return;cancel();operation="edit";memberName=selectedMember.name;memberMtu=String(selectedMember.mtu);}
    function request(){
        if(!ready||!operation)return false;
        let d={};
        if(operation==="detach"){if(!selectedExact||!confirmedDetach)return false;d={confirmed:true};}
        else{if(!validDraft||operation==="add"&&chosenDevice<0||operation==="edit"&&!selectedExact)return false;d={name:memberName,mtu:Number(memberMtu)};if(operation==="add")Object.assign(d,{devicePath:selectedDevice.path,deviceName:selectedDevice.name,deviceMac:selectedDevice.permanentMac});}
        return owner.controllerMember(profile,operation,d,operation==="add"?null:selectedMember);
    }
    onProfileChanged:{if(!members.some(r=>ReadPolicy.exactProfileReceipt(r,selectedMember)))selectedMember=null;cancel();}
    Connections{target:root.owner;function onSettled(ok,result,action){if(action!=="controller-member")return;if(ok){root.cancel();root.selectedMember=null;}}}
    NetworkHashText{width:parent.width;text:(profile?.type??"CONTROLLER").toUpperCase()+" CONNECTIONS";font.pixelSize:10;color:Colors.cyan}
    Row{
        width:parent.width;height:115;spacing:4
        Rectangle{
            width:Math.max(50,parent.width-76);height:parent.height;color:Colors.black;border.width:1;border.color:Colors.cyan
            ListView{id:list;anchors.fill:parent;anchors.margins:2;anchors.rightMargin:2+bar.reservedExtent;clip:true;spacing:2;model:root.members;boundsBehavior:Flickable.StopAtBounds
                delegate:ModeButton{required property var modelData;required property int index;objectName:"networkControllerMember_"+index;width:list.width;height:34;textOnly:true;bordered:true;labelText:modelData.name+" // "+(modelData.interfaceName||"UNBOUND")+(modelData.active?" // ACTIVE":modelData.editable?"":" // READ ONLY");labelFontSize:8;selected:ReadPolicy.exactProfileReceipt(modelData,root.selectedMember);interactive:!root.owner.busy&&!root.operation;onTriggered:root.selectedMember=modelData}
            }
            NeonScrollBar{id:bar;flickable:list;geometryHost:parent;visible:list.contentHeight>list.height}
            NetworkHashText{anchors.centerIn:parent;visible:list.count===0;text:"NO SAVED PORTS";font.pixelSize:9;color:Colors.white}
        }
        Column{width:72;spacing:4
            ModeButton{objectName:"networkControllerMemberAdd";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"ADD";interactive:root.ready&&!root.operation&&root.availableDevices.length>0;onTriggered:root.openAdd()}
            ModeButton{objectName:"networkControllerMemberEdit";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"EDIT";interactive:root.ready&&!root.operation&&root.selectedExact;onTriggered:root.openEdit()}
            ActionButton{objectName:"networkControllerMemberDelete";width:parent.width;height:28;label:"DELETE";accentColor:Colors.red;available:root.ready&&!root.operation&&root.selectedExact;acceptedButtons:Qt.LeftButton;onTriggered:{root.cancel();root.operation="detach";root.confirmedDetach=true;}}
        }
    }
    NetworkHashText{width:parent.width;visible:root.parentDirty||root.profile?.active===true||root.availableDevices.length===0;text:root.parentDirty?"SAVE OR DISCARD CONTROLLER DRAFT FIRST":root.profile?.active===true?"ACTIVE CONTROLLER // MEMBER EDITS REQUIRE INACTIVE PROFILE":"NO INACTIVE MANAGED ETHERNET PORT AVAILABLE";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    Column{
        width:parent.width;spacing:3;visible:!!root.operation
        NetworkHashText{width:parent.width;text:root.operation==="add"?"ADD NEW INACTIVE ETHERNET PORT":root.operation==="edit"?"EDIT EXACT SAVED PORT":"DETACH EXACT PORT // PROFILE RETAINED, AUTOCONNECT OFF";font.pixelSize:10;color:root.operation==="detach"?Colors.red:Colors.cyan;wrapMode:Text.Wrap}
        SoulCanvasCombo{objectName:"networkControllerPortDevice";visible:root.operation==="add";width:parent.width;height:28;model:root.availableDevices.map(d=>d.name+" // "+d.permanentMac);currentIndex:root.chosenDevice;enabled:root.ready;onActivated:i=>{root.selectedDevice=root.availableDevices[i];root.memberName=root.selectedDevice.name+" port";}}
        NetworkHashText{visible:root.operation!=="detach";width:parent.width;text:"PORT PROFILE NAME";font.pixelSize:9;color:Colors.cyan}
        Rectangle{visible:root.operation!=="detach";width:parent.width;height:27;color:Colors.black;border.width:1;border.color:memberNameInput.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:memberNameInput;objectName:"networkControllerPortName";anchors.fill:parent;anchors.margins:4;maximumLength:128;color:Colors.white;font.pixelSize:11;text:root.memberName;selectByMouse:true;readOnly:!root.ready;onTextEdited:root.memberName=text}
        }
        NetworkHashText{visible:root.operation!=="detach";width:parent.width;text:"MTU // BYTES (0 = AUTOMATIC)";font.pixelSize:9;color:Colors.cyan}
        Rectangle{visible:root.operation!=="detach";width:parent.width;height:27;color:Colors.black;border.width:1;border.color:memberMtuInput.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:memberMtuInput;objectName:"networkControllerPortMtu";anchors.fill:parent;anchors.margins:4;maximumLength:5;inputMethodHints:Qt.ImhDigitsOnly;color:Colors.white;font.pixelSize:11;text:root.memberMtu;selectByMouse:true;readOnly:!root.ready;onTextEdited:root.memberMtu=text}
        }
        Row{width:parent.width;height:30;spacing:4
            SaveButton{objectName:"networkControllerPortSave";width:32;height:30;visible:root.operation!=="detach";available:root.ready&&root.validDraft&&(root.operation==="add"?root.chosenDevice>=0:root.selectedExact);onSaveRequested:root.request()}
            ActionButton{objectName:"networkControllerPortConfirmDetach";visible:root.operation==="detach";width:90;height:30;label:"DETACH";accentColor:Colors.red;available:root.ready&&root.selectedExact;onTriggered:root.request()}
            ActionButton{objectName:"networkControllerPortCancel";width:72;height:30;label:"CANCEL";accentColor:Colors.red;available:!root.owner.busy;onTriggered:root.cancel()}
        }
    }
}
