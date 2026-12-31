import QtQuick
import "../components"

Item {
    id:pane
    required property var owner
    required property string profileType
    property var selected:null
    property bool autoconnect:true
    property bool confirmDelete:false
    property bool creatingHidden:false
    property string selectedDevice:""
    property bool confirmActivate:false
    property bool confirmDisconnect:false
    property bool changingPassword:false
    readonly property var readyDevices:owner.devices.filter(d=>d.ready)
    readonly property var activeTarget:readyDevices.find(d=>d.path===selectedDevice)??null
    property bool dirty:false
    property var touchedIp:({ipv4:false,ipv6:false})
    signal leave()
    function select(row){
        selected=row;profileName.text=row.name;autoconnect=row.autoconnect;priority.text=String(row.priority);
        ip4.load(row.ipv4);ip6.load(row.ipv6)
        confirmDelete=false;confirmActivate=false;confirmDisconnect=false;changingPassword=false;selectedDevice=readyDevices.length===1?readyDevices[0].path:"";dirty=false;touchedIp={ipv4:false,ipv6:false};editScroll.contentY=0
    }
    function refresh(){
        if(owner.busy)return
        selected=null;dirty=false;confirmDelete=false;creatingHidden=false;owner.read(profileType)
    }
    function draft(){
        const n=Number(priority.text)
        if(!/^-?\d{1,3}$/.test(priority.text)||!Number.isInteger(n)||n< -999||n>999)return null
        let d={autoconnect:autoconnect,priority:n};if(profileName.text!==selected?.name)d.name=profileName.text
        if(touchedIp.ipv4)d.ipv4=ip4.draft()
        if(touchedIp.ipv6)d.ipv6=ip6.draft()
        return d
    }
    function save(){const d=draft();if(selected&&d&&!owner.busy&&!owner.outcomeUnknown)owner.edit(selected,d)}
    Component.onCompleted:refresh()
    Connections{
        target:pane.owner
        function onSettled(ok,result,action){
            if(!ok)return
            if(action==="create-hidden"&&result.profile){pane.creatingHidden=false;pane.select(result.profile)}
            else if(["edit","activate","disconnect","password"].includes(action)&&result.profile?.id===pane.selected?.id)pane.select(result.profile)
            else if(action==="delete"&&result.id===pane.selected?.id){pane.selected=null;pane.confirmDelete=false;pane.dirty=false}
        }
    }
    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan}
    Column{
        id:header
        anchors{left:parent.left;right:parent.right;top:parent.top;margins:5} spacing:4
        Row{
            width:parent.width;height:27;spacing:4
            ModeButton{objectName:"networkProfilesBack";width:(parent.width-8)/2;height:parent.height;textOnly:true;bordered:true;
                labelText:pane.creatingHidden?"CANCEL HIDDEN NETWORK":pane.dirty?"BACK / DISCARD DRAFT":"BACK";interactive:!pane.owner.busy;onTriggered:{
                    if(pane.creatingHidden){pane.creatingHidden=false}else if(pane.selected){pane.selected=null;pane.dirty=false;pane.confirmDelete=false}else pane.leave()
                }}
            ModeButton{objectName:"networkProfilesRefresh";width:(parent.width-8)/2;height:parent.height;textOnly:true;bordered:true;
                labelText:pane.dirty?"DISCARD / REFRESH":"REFRESH";interactive:!pane.owner.busy;onTriggered:pane.refresh()}
        }
        ModeButton{
            objectName:"networkNewHiddenProfile";visible:pane.profileType==="wifi"&&!pane.selected&&!pane.creatingHidden
            width:parent.width;height:30;textOnly:true;bordered:true;labelText:"ADD HIDDEN WI-FI";interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!!pane.owner.ownerToken
            onTriggered:pane.creatingHidden=true
        }
        GohuText{width:parent.width;text:pane.owner.notice;font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap;textFormat:Text.PlainText}
    }
    Item{
        id:body
        anchors{top:header.bottom;topMargin:4;left:parent.left;right:parent.right;bottom:parent.bottom;margins:5}
        ListView{
            id:list;objectName:"networkSavedProfileList";anchors.fill:parent;anchors.rightMargin:listBar.reservedExtent
            visible:!pane.selected&&!pane.creatingHidden;clip:true;spacing:4;model:pane.owner.profiles.filter(r=>r.type===pane.profileType)
            delegate:ModeButton{
                required property var modelData
                required property int index
                objectName:"networkSavedProfile_"+index
                width:list.width;height:32;textOnly:true;bordered:true
                labelText:modelData.name+"  //  "+(modelData.active?"ACTIVE":modelData.security)
                interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown
                onTriggered:pane.select(modelData)
            }
        }
        NeonScrollBar{id:listBar;flickable:list;geometryHost:body;visible:list.visible&&list.contentHeight>list.height}
        GohuText{anchors.centerIn:parent;visible:list.visible&&list.count===0&&!pane.owner.busy;text:"NO SAVED PROFILES";color:Colors.white;font.pixelSize:11}
        Flickable{
            id:editScroll;objectName:"networkProfileEditor";anchors.fill:parent;anchors.rightMargin:editBar.reservedExtent
            visible:!!pane.selected&&!pane.creatingHidden;clip:true;contentWidth:width;contentHeight:editBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Column{
                id:editBody;width:editScroll.width;spacing:5
                GohuText{width:parent.width;text:pane.selected?.name??"";textFormat:Text.PlainText;elide:Text.ElideRight;font.pixelSize:13;color:Colors.white}
                GohuText{visible:pane.selected?.type==="wifi";width:parent.width;text:"SSID // "+(pane.selected?.ssid??"");textFormat:Text.PlainText;font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight}
                ProfileField{id:profileName;objectName:"networkProfileName";width:parent.width;caption:"PROFILE NAME";maximumLength:128;onEdited:pane.dirty=true}
                GohuText{width:parent.width;text:(pane.selected?.active?"ACTIVE • CHANGES APPLY NEXT CONNECTION":"SAVED PROFILE")+(pane.selected?.hidden?" • HIDDEN SSID":"");font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                ModeButton{objectName:"networkProfileAutoconnect";width:parent.width;height:28;textOnly:true;bordered:true;
                    selected:pane.autoconnect;labelText:pane.autoconnect?"AUTOCONNECT ON":"AUTOCONNECT OFF";
                    interactive:!pane.owner.busy;onTriggered:{pane.autoconnect=!pane.autoconnect;pane.dirty=true}}
                ProfileField{id:priority;objectName:"networkProfilePriority";width:parent.width;caption:"AUTOCONNECT PRIORITY (-999 … 999)";maximumLength:4;onEdited:pane.dirty=true}
                IpEditor{id:ip4;objectName:"networkProfileIpv4";width:parent.width;family:4;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv4:true});pane.dirty=true}}
                IpEditor{id:ip6;objectName:"networkProfileIpv6";width:parent.width;family:6;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv6:true});pane.dirty=true}}
                ModeButton{objectName:"networkProfileSave";width:parent.width;height:30;textOnly:true;bordered:true;labelText:"SAVE PROFILE";
                    interactive:pane.dirty&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&pane.draft()!==null;opacity:interactive?1:.45;onTriggered:pane.save()}
                GohuText{visible:pane.selected?.type==="wifi"&&!pane.selected?.active;width:parent.width;text:"CONNECT ON ADAPTER";font.pixelSize:9;color:Colors.cyan}
                Repeater{
                    model:pane.selected?.type==="wifi"&&!pane.selected?.active?pane.readyDevices:[]
                    ModeButton{required property var modelData;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.name+(modelData.active?" // CURRENTLY CONNECTED":"")
                        selected:pane.selectedDevice===modelData.path;onTriggered:{pane.selectedDevice=modelData.path;pane.confirmActivate=false}}
                }
                ModeButton{objectName:"networkProfileConnect";visible:pane.selected?.type==="wifi"&&!pane.selected?.active;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.confirmActivate?"CONFIRM SWITCH TO THIS PROFILE":pane.activeTarget?.active?"SWITCH CONNECTION":"CONNECT SAVED PROFILE"
                    interactive:!!pane.activeTarget&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;opacity:interactive?1:.45
                    onTriggered:if(pane.activeTarget.active&&!pane.confirmActivate)pane.confirmActivate=true;else pane.owner.activate(pane.selected,pane.selectedDevice)}
                ModeButton{objectName:"networkProfilePassword";visible:pane.selected?.passwordEditable===true;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.changingPassword?"CANCEL PASSWORD CHANGE":"REPLACE SAVED PASSWORD";interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;
                    onTriggered:pane.changingPassword=!pane.changingPassword}
                Loader{width:parent.width;height:item?.implicitHeight??0;active:pane.changingPassword&&pane.selected?.passwordEditable===true
                    sourceComponent:NetworkSavedPasswordPane{owner:pane.owner;profile:pane.selected;onSubmitRequested:secret=>pane.owner.replacePassword(pane.selected,secret)}
                }
                ModeButton{objectName:"networkProfileDisconnect";visible:pane.selected?.type==="wifi"&&pane.selected?.active===true;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.confirmDisconnect?"CONFIRM DISCONNECT THIS PROFILE":"DISCONNECT SAVED PROFILE";
                    interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;opacity:interactive?1:.45
                    onTriggered:if(pane.confirmDisconnect)pane.owner.disconnect(pane.selected);else pane.confirmDisconnect=true}
                ModeButton{objectName:"networkProfileDelete";width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.selected?.active?"DISCONNECT BEFORE DELETE":pane.confirmDelete?"CONFIRM DELETE EXACT PROFILE":"DELETE SAVED PROFILE";
                    interactive:!!pane.selected&&!pane.selected.active&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;
                    onTriggered:if(pane.confirmDelete)pane.owner.remove(pane.selected);else pane.confirmDelete=true}
                ModeButton{visible:pane.confirmDelete;width:parent.width;height:28;textOnly:true;bordered:true;labelText:"CANCEL DELETE";onTriggered:pane.confirmDelete=false}
            }
        }
        Loader{anchors.fill:parent;active:pane.creatingHidden
            sourceComponent:NetworkHiddenProfilePane{owner:pane.owner;onCancel:pane.creatingHidden=false}
        }
        NeonScrollBar{id:editBar;flickable:editScroll;geometryHost:body;visible:editScroll.visible&&editScroll.contentHeight>editScroll.height}
    }
    component ProfileField: Column{
        id:field
        property string caption:""
        property alias text:input.text
        property alias maximumLength:input.maximumLength
        signal edited()
        spacing:2
        GohuText{width:parent.width;text:field.caption;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
        Rectangle{
            width:parent.width;height:27;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:input;anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:1024;Accessible.name:field.caption;onTextEdited:field.edited()}
        }
    }
    component IpEditor: Column{
        id:ip
        required property int family
        property bool supported:false
        property string method:""
        property bool ignoreAutoDns:false
        property bool expanded:false
        readonly property var choices:family===4?["auto","manual","disabled"]:["auto","manual","disabled","link-local"]
        signal edited()
        function load(row){supported=row.editable;method=row.method;ignoreAutoDns=row.ignoreAutoDns;addresses.text=row.addresses.join(", ");gateway.text=row.gateway;dns.text=row.dns.join(", ");expanded=false}
        function draft(){return {method:method,addresses:addresses.text.split(",").map(s=>s.trim()).filter(s=>s.length),gateway:gateway.text.trim(),dns:dns.text.split(",").map(s=>s.trim()).filter(s=>s.length),ignoreAutoDns:ignoreAutoDns}}
        spacing:3
        ModeButton{width:parent.width;height:28;textOnly:true;bordered:true;selected:ip.expanded;labelText:"IPv"+ip.family+" // "+ip.method.toUpperCase()+(ip.supported?"":" (ADVANCED EDITOR)");interactive:ip.supported;onTriggered:ip.expanded=!ip.expanded}
        Row{
            width:parent.width;height:visible?27:0;visible:ip.expanded;spacing:3
            Repeater{model:ip.choices;ModeButton{required property string modelData;width:(parent.width-3*(ip.choices.length-1))/ip.choices.length;height:parent.height;textOnly:true;bordered:true;labelText:modelData==="auto"?"AUTO":modelData==="manual"?"STATIC":modelData.toUpperCase();labelFontSize:9;selected:ip.method===modelData;
                onTriggered:{ip.method=modelData;if(modelData==="disabled"||modelData==="link-local"){addresses.text="";gateway.text="";dns.text="";ip.ignoreAutoDns=false}ip.edited()}}}
        }
        ProfileField{id:addresses;visible:ip.expanded;width:parent.width;caption:"ADDRESSES / PREFIX (COMMA-SEPARATED)";onEdited:ip.edited()}
        ProfileField{id:gateway;visible:ip.expanded;width:parent.width;caption:"GATEWAY (OPTIONAL)";onEdited:ip.edited()}
        ProfileField{id:dns;visible:ip.expanded;width:parent.width;caption:"DNS SERVERS (COMMA-SEPARATED)";onEdited:ip.edited()}
        ModeButton{visible:ip.expanded;width:parent.width;height:27;textOnly:true;bordered:true;selected:ip.ignoreAutoDns;labelText:ip.ignoreAutoDns?"MANUAL DNS ONLY":"ALLOW AUTOMATIC DNS";onTriggered:{ip.ignoreAutoDns=!ip.ignoreAutoDns;ip.edited()}}
    }
}
