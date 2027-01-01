import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// First-party form. The provider owns validation and exact save receipts.
Item {
    id: root
    objectName:"networkNativeVpnPane"
    property string mode: ""
    property var receipt: null
    property bool activeForm: false
    property bool busy: false
    property bool hold: false
    property string status: ""
    property var fields: []
    property var values: ({})
    property string profileName: ""
    property var request: null
    property bool reviewed: false
    property string operation: ""
    property bool terminalSeen: false
    signal saved(string mode)
    signal fallback(string mode, var receipt)
    function begin(selected, exact) {
        if(busy||hold||activeForm||worker.running||!selected.startsWith("vpn-"))return false
        mode=selected;receipt=exact;activeForm=true;fields=[];values=({});profileName="";reviewed=false
        dispatch("read");return true
    }
    property bool discardPending: false
    function discard() {
        if(busy){discardPending=true;return false}
        if(reviewed&&worker.running){return cancelReview(true)}
        discardPending=false;fields=[];values=({});profileName="";receipt=null;reviewed=false;activeForm=false
        return true
    }
    function change(key, value) {
        if(busy||reviewed)return
        let next=Object.assign({},values);next[key]=value;values=next
    }
    function valueFor(field) {
        return Object.prototype.hasOwnProperty.call(values,field.key)?values[field.key]:String(field.default??"")
    }
    property bool closeAfterCancel: false
    function cancelReview(close) {
        if(!reviewed||!worker.running||busy)return false
        closeAfterCancel=close;operation="cancel";busy=true;reviewed=false
        worker.write(JSON.stringify({action:"cancel"})+"\n");return true
    }
    function dispatch(action) {
        if(busy||hold)return false
        if(action==="save"){
            if(!reviewed||!worker.running)return false
            operation="save";reviewed=false;busy=true;status="SAVING INACTIVE VPN"
            worker.write(JSON.stringify({action:"commit"})+"\n");return true
        }
        if(worker.running)return false
        request={action:action,mode:mode,receipt:receipt,name:profileName,values:values}
        status=action==="read"?"OPENING NATIVE VPN FORM":"CHECKING INSTALLED PROVIDER"
        operation=action;busy=true;terminalSeen=false
        worker.running=true;return true
    }
    function receive(line) {
        let reply={}
        try {reply=JSON.parse(line)}catch(_){}
        let code=String(reply.code??"")
        const action=operation
        request=null
        if(action==="review"&&code==="REVIEWED"){
            busy=false;reviewed=true;operation="approval";if(discardPending){discardPending=false;cancelReview(true);return}status="REVIEWED // "+(receipt?"NEXT CONNECTION":"NEW INACTIVE PROFILE")+
                (Number(reply.materialCount)>0?" // "+reply.materialCount+" MATERIAL ITEM(S) TO COPY":"")
            return
        }
        terminalSeen=true;busy=false
        if(discardPending&&action!=="save"){discardPending=false;discard();return}
        if(action==="cancel"&&code==="CANCELLED"){
            if(closeAfterCancel)discard()
            else status="REVIEW CANCELLED // EDIT FORM"
            closeAfterCancel=false;return
        }
        if(action==="read"&&code==="READY"&&Array.isArray(reply.fields)){
            fields=reply.fields;profileName=String(reply.name??"");status="VPN CONFIGURATION // "+mode.slice(4).toUpperCase()
            return
        }
        if(action==="save"&&["SAVED_INACTIVE","SAVED_EXISTING"].includes(code)){
            let selected=mode;discard();status="VPN SAVED // INACTIVE";saved(selected);return
        }
        if(action==="save"&&code!=="STALE_PROFILE"){
            hold=true;values=({});fields=[];reviewed=false;status="OUTCOME UNKNOWN // CHECK SAVED PROFILES";return
        }
        reviewed=false
        status=code==="EDITOR_UNAVAILABLE"?"INSTALLED PROVIDER UNAVAILABLE":code==="STALE_PROFILE"?"SAVED PROFILE CHANGED // REFRESH":
            code==="PROVIDER_FIELD_UNSUPPORTED"?"FIELD NOT ACCEPTED BY INSTALLED PROVIDER // CHECK OPTIONS":
            code==="SECRET_REPLACEMENT_REFUSED"||code==="MATERIAL_REPLACEMENT_REFUSED"?"EXISTING CREDENTIAL REPLACEMENT NOT ADMITTED":"CONFIGURATION REFUSED // CHECK REQUIRED FIELDS"
    }
    Process {
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/vpn_native_editor.py")]
        stdinEnabled:true
        onStarted:if(root.request)write(JSON.stringify(root.request)+"\n")
        stdout:SplitParser{splitMarker:"\n";onRead:line=>root.receive(line)}
        onExited:(code,signal)=>settleExit.restart()
    }
    Timer {
        id:settleExit;interval:100
        onTriggered:if(!worker.running&&!root.terminalSeen){
            root.reviewed=false;root.receive(JSON.stringify({code:root.operation==="save"?"OUTCOME_UNKNOWN":"EDITOR_UNAVAILABLE"}))
        }
    }
    Flickable {
        id:form
        objectName:"vpnNativeFlickable"
        anchors.fill:parent;anchors.rightMargin:bar.visible?bar.reservedExtent:0
        contentWidth:width;contentHeight:fieldsColumn.implicitHeight
        clip:true;boundsBehavior:Flickable.StopAtBounds
        Column {
            id:fieldsColumn
            width:form.width;spacing:6
            NetworkHashText{width:parent.width;text:root.status;wrapMode:Text.Wrap;font.pixelSize:11;color:Colors.cyan}
            NetworkHashText{width:parent.width;visible:root.fields.length>0;text:"PROFILE NAME";font.pixelSize:10;color:Colors.white}
            Rectangle {
                width:parent.width;height:29;visible:root.fields.length>0;color:Colors.dark;border.width:1;border.color:Colors.purple
                ApolloTextInput{objectName:"vpnNativeName";anchors.fill:parent;anchors.margins:5;text:root.profileName;color:Colors.white;readOnly:root.busy||root.reviewed;maximumLength:128;font.pixelSize:12;onTextEdited:root.profileName=text}
            }
            Repeater {
                model:root.fields
                Column {
                    id:entry
                    required property var modelData
                    required property int index
                    width:parent.width;spacing:3
                    visible:modelData.conditional!=="TOKEN"||modelData.tokenModes?.includes(root.valueFor({key:"stoken_source",default:"disabled"}))
                    NetworkHashText{width:parent.width;visible:entry.index===0||root.fields[entry.index-1].group!==entry.modelData.group;text:entry.modelData.group;color:Colors.cyan;font.pixelSize:11}
                    NetworkHashText{width:parent.width;text:entry.modelData.label+(entry.modelData.required?" *":"");color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
                    ModeButton {
                        objectName:"vpnNativeOption_"+entry.index
                        width:parent.width;height:visible?28:0
                        visible:["choice","flag"].includes(entry.modelData.kind)
                        interactive:!root.busy&&!root.reviewed&&!entry.modelData.locked
                        textOnly:true;bordered:true
                        labelText:(root.valueFor(entry.modelData)||"DEFAULT").toUpperCase()
                        onTriggered:{
                            let options=entry.modelData.kind==="flag"?["no","yes"]:["",...entry.modelData.options]
                            root.change(entry.modelData.key,options[(options.indexOf(root.valueFor(entry.modelData))+1)%options.length])
                        }
                    }
                    Rectangle {
                        width:parent.width;height:visible?29:0;visible:!["choice","flag"].includes(entry.modelData.kind)
                        color:Colors.dark;border.width:1;border.color:Colors.purple
                        ApolloTextInput {
                            objectName:"vpnNativeField_"+entry.index
                            anchors.fill:parent;anchors.margins:5
                            color:Colors.white;font.pixelSize:11
                            text:entry.modelData.locked?"EXISTING // PRESERVED":root.valueFor(entry.modelData)
                            readOnly:root.busy||root.reviewed||entry.modelData.locked===true
                            echoMode:entry.modelData.kind==="secret"&&!entry.modelData.locked?TextInput.Password:TextInput.Normal
                            readonly property bool secretMasked:echoMode===TextInput.Password
                            maximumLength:8192
                            onTextEdited:root.change(entry.modelData.key,text)
                        }
                    }
                }
            }
            NetworkHashText{width:parent.width;visible:root.fields.length>0;text:"NO AUTOMATIC CONNECTION. EXECUTABLE WRAPPERS REFUSED. Existing credentials and material replacements remain locked.";wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.orange}
            ModeButton{objectName:"vpnNativeReview";width:parent.width;height:28;visible:root.fields.length>0&&!root.reviewed;textOnly:true;bordered:true;labelText:"REVIEW";interactive:!root.busy&&!root.hold&&!worker.running;onTriggered:root.dispatch("review")}
            ModeButton{objectName:"vpnNativeSave";width:parent.width;height:28;visible:root.reviewed;textOnly:true;bordered:true;labelText:"SAVE INACTIVE";interactive:!root.busy&&!root.hold;onTriggered:root.dispatch("save")}
            ModeButton{width:parent.width;height:28;visible:root.reviewed;textOnly:true;bordered:true;labelText:"BACK TO FORM";interactive:!root.busy;onTriggered:root.cancelReview(false)}
            ModeButton{objectName:"vpnNativeCancel";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"CANCEL";interactive:!root.busy;onTriggered:root.discard()}
            ModeButton{width:parent.width;height:28;textOnly:true;bordered:true;labelText:"INSTALLED PROVIDER FORM // FALLBACK";interactive:!root.busy&&!root.hold&&!root.reviewed;onTriggered:{let selected=root.mode;let exact=root.receipt;root.discard();root.status="";root.fallback(selected,exact)}}
        }
    }
    NeonScrollBar{id:bar;flickable:form;geometryHost:root;geometryMode:"viewport";viewportHasEndpointClearance:true;x:form.width+(reservedExtent-width)/2;visible:form.contentHeight>form.height}
}
