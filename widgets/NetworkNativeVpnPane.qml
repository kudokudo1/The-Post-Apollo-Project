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
    property string fileTarget:""
    property bool fileSessionBusy:false
    property string fileKind:""
    property string fileOutput:""
    property string fileFrame:""
    property bool fileOutputSeen:false
    property bool fileExitSeen:false
    property bool fileExitOk:false
    readonly property bool choosingFile:fileTarget.length>0
    function firstVisibleInGroup(index) {
        for(let i=index-1;i>=0;i--)if(fieldVisible(fields[i],values))return fields[i].group!==fields[index].group
        return true
    }
    function fieldVisible(field,draft) {
        const conditions=field.when??({})
        for(const key of Object.keys(conditions)){
            const spec=fields.find(f=>f.key===key)
            const value=Object.prototype.hasOwnProperty.call(draft,key)?draft[key]:String(spec?.default??"")
            if(!conditions[key].includes(value))return false
        }
        if(field.conditional==="TOKEN"){
            const token=fields.find(f=>f.key==="stoken_source")
            const selected=Object.prototype.hasOwnProperty.call(draft,"stoken_source")?draft.stoken_source:String(token?.default??"disabled")
            return field.tokenModes?.includes(selected)??false
        }
        if(field.kind==="secret"){
            const keeper=fields.find(f=>f.secretFlag===field.key)
            if(keeper&&!keeper.locked){
                const flag=Object.prototype.hasOwnProperty.call(draft,keeper.key)?draft[keeper.key]:keeper.default
                if(!["0","1"].includes(flag))return false
            }
        }
        return true
    }
    function cancelPicker(){
        if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);fileTarget="";fileOutput="";fileFrame="";if(picker.running)picker.running=false;else fileSessionBusy=false
    }
    function chooseFile(field){
        if(!activeForm||!visible||busy||reviewed||fileSessionBusy||picker.running||field.locked||!["path","directory"].includes(field.kind))return false
        fileTarget=field.key;fileSessionBusy=true;fileOutput="";fileOutputSeen=false;fileExitSeen=false;fileExitOk=false
        fileKind=field.kind==="directory"?"crl-dir":field.key.toLowerCase().includes("key")||field.key==="ta"||field.key.startsWith("tls-crypt")?"key":field.key.toLowerCase().includes("ca")?"ca":"client"
        const exact=receipt,key=field.key;
        const admitted=CredenzaFilePicker.request(root,{mode:field.kind==="directory"?"directory":"file",
            title:field.kind==="directory"?"SELECT OPENVPN LIVE REVOCATION DIRECTORY":"SELECT LOCAL VPN MATERIAL",extensions:[]},
            urls=>{
                if(!activeForm||!visible||reviewed||busy||receipt!==exact||fileTarget!==key||!fieldVisible(field,values)){cancelPicker();return;}
                fileFrame=JSON.stringify({uri:urls[0]})+"\n";picker.running=true;
            },()=>{cancelPicker();status="FILE SELECTION CANCELLED";});
        if(!admitted){cancelPicker();status="FILE PICKER UNAVAILABLE";}
        return admitted;
    }
    onVisibleChanged:if(!visible)cancelPicker()
    Component.onDestruction:cancelPicker()
    function finishPicker(){
        if(!choosingFile||!fileOutputSeen||!fileExitSeen)return
        const key=fileTarget;fileTarget="";fileSessionBusy=false;let reply={}
        try{reply=JSON.parse(fileOutput)}catch(_){}
        fileOutput=""
        if(fileExitOk&&reply.ok===true&&typeof reply.path==="string"&&activeForm&&!reviewed)change(key,reply.path)
        else if(reply.code!=="CANCELLED")status="LOCAL FILE NOT ADMITTED"
    }
    Process{
        id:picker
        objectName:"networkVpnSelectionWorker"
        command:root.fileKind==="crl-dir"?["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/vpn_crl_directory.py"),"--inspect-stdin"]:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/enterprise_file_picker.py"),root.fileKind,"--inspect-stdin"]
        stdinEnabled:true
        onStarted:{if(root.fileFrame){write(root.fileFrame);root.fileFrame="";}else running=false;}
        stdout:StdioCollector{onStreamFinished:{if(root.choosingFile){root.fileOutput=text;root.fileOutputSeen=true;root.finishPicker()}}}
        onExited:(code,signal)=>{if(root.choosingFile){root.fileExitSeen=true;root.fileExitOk=code===0&&signal===0;root.finishPicker()}else root.fileSessionBusy=false}
    }
    function discard() {
        cancelPicker();if(busy){discardPending=true;return false}
        if(reviewed&&worker.running){return cancelReview(true)}
        if(activeForm&&!hold)status="VPN EDIT CANCELLED"
        discardPending=false;fields=[];values=({});profileName="";receipt=null;reviewed=false;activeForm=false
        return true
    }
    function change(key, value) {
        if(busy||reviewed)return
        let next=Object.assign({},values);next[key]=value
        for(const f of fields)if(!fieldVisible(f,next))delete next[f.key]
        values=next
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
    function cancelCheck(){
        if(!busy||!["read","review"].includes(operation))return false
        operation="cancel-check";discardPending=true;status="CANCELLING VALIDATION";worker.running=false
        settleExit.restart();return true
    }
    function dispatch(action) {
        if(busy||hold||choosingFile)return false
        if(action==="save"){
            if(!reviewed||!worker.running)return false
            operation="save";reviewed=false;busy=true;status="SAVING INACTIVE VPN"
            worker.write(JSON.stringify({action:"commit"})+"\n");return true
        }
        if(worker.running)return false
        request={action:action,mode:mode,receipt:receipt,name:profileName,values:values}
        status=action==="read"?"OPENING NATIVE VPN FORM":"CHECKING INSTALLED PROVIDER"
        operation=action;busy=true;terminalSeen=false
        checkDeadline.restart();worker.running=true;return true
    }
    function receive(line) {
        let reply={}
        try {reply=JSON.parse(line)}catch(_){}
        let code=String(reply.code??"")
        const action=operation
        request=null;checkDeadline.stop()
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
        if(action==="save"&&!["STALE_PROFILE","CRL_DIRECTORY_CHANGED"].includes(code)){
            hold=true;values=({});fields=[];reviewed=false;status="OUTCOME UNKNOWN // CHECK SAVED PROFILES";return
        }
        reviewed=false
        status=code==="EDITOR_UNAVAILABLE"?"INSTALLED PROVIDER UNAVAILABLE":code==="STALE_PROFILE"?"SAVED PROFILE CHANGED // REFRESH":code==="CRL_DIRECTORY_CHANGED"?"REVOCATION DIRECTORY CHANGED // REVIEW AGAIN":
            code==="INVALID_CRL_DIRECTORY"?"CHOOSE A VALID LOCAL REVOCATION DIRECTORY":code==="PROVIDER_FIELD_UNSUPPORTED"?"FIELD NOT ACCEPTED BY INSTALLED PROVIDER // CHECK OPTIONS":
            code==="SECRET_STORAGE_REQUIRED"?"SELECT PASSWORD STORAGE BEFORE ENTERING A NEW SECRET":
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
    Timer{id:checkDeadline;interval:20000;onTriggered:if(root.busy&&["read","review"].includes(root.operation))root.status="PROVIDER STILL CHECKING // CANCEL IF NEEDED"}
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
                    visible:root.fieldVisible(modelData,root.values)
                    property bool reveal:false
                    NetworkHashText{width:parent.width;visible:root.firstVisibleInGroup(entry.index);text:entry.modelData.group;color:Colors.cyan;font.pixelSize:11}
                    NetworkHashText{width:parent.width;text:entry.modelData.label+(entry.modelData.required?" *":"");color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
                    NetworkSettingsModeButton {
                        objectName:"vpnNativeOption_"+entry.index
                        width:parent.width;height:visible?28:0
                        visible:["choice","flag"].includes(entry.modelData.kind)
                        interactive:!root.busy&&!root.reviewed&&!entry.modelData.locked
                        textOnly:true;bordered:true
                        labelText:String(entry.modelData.optionLabels?.[root.valueFor(entry.modelData)]??(root.valueFor(entry.modelData)||"DEFAULT")).toUpperCase()
                        onTriggered:{
                            let options=entry.modelData.kind==="flag"?["no","yes"]:entry.modelData.secretFlag||entry.modelData.compound?entry.modelData.options:["",...entry.modelData.options]
                            root.change(entry.modelData.key,options[(options.indexOf(root.valueFor(entry.modelData))+1)%options.length])
                        }
                    }
                    Rectangle {
                        width:parent.width;height:visible?29:0;visible:!["choice","flag","notice"].includes(entry.modelData.kind)
                        color:Colors.dark;border.width:1;border.color:Colors.purple
                        ApolloTextInput {
                            objectName:"vpnNativeField_"+entry.index
                            anchors.fill:parent;anchors.margins:5;clip:true
                            color:Colors.white;font.pixelSize:11
                            text:entry.modelData.locked?"EXISTING // PRESERVED":root.valueFor(entry.modelData)
                            readOnly:root.busy||root.reviewed||entry.modelData.locked===true
                            echoMode:entry.modelData.kind==="secret"&&!entry.modelData.locked&&(!entry.reveal||root.busy||root.reviewed)?TextInput.Password:TextInput.Normal
                            readonly property bool secretMasked:echoMode===TextInput.Password
                            maximumLength:8192
                            onTextEdited:root.change(entry.modelData.key,text)
                        }
                    }
                    NetworkHashText{width:parent.width;visible:entry.modelData.kind==="notice";text:entry.modelData.default;font.pixelSize:10;color:Colors.orange;wrapMode:Text.Wrap}
                    NetworkSettingsModeButton {
                        objectName:"vpnNativeReveal_"+entry.index
                        width:parent.width;height:visible?24:0;visible:entry.modelData.kind==="secret"&&!entry.modelData.locked
                        textOnly:true;bordered:true;labelText:entry.reveal?"HIDE":"SHOW";interactive:!root.busy&&!root.reviewed
                        onTriggered:entry.reveal=!entry.reveal
                    }
                    NetworkSettingsModeButton {
                        objectName:"vpnNativeChooseFile_"+entry.index
                        width:parent.width;height:visible?24:0;visible:["path","directory"].includes(entry.modelData.kind)&&!entry.modelData.locked
                        textOnly:true;bordered:true;labelText:entry.modelData.kind==="directory"?"CHOOSE LOCAL DIRECTORY":"CHOOSE LOCAL FILE";interactive:!root.busy&&!root.reviewed&&!root.fileSessionBusy
                        onTriggered:root.chooseFile(entry.modelData)
                    }
                }
            }
            NetworkHashText{width:parent.width;visible:root.fields.length>0;text:"NO AUTOMATIC CONNECTION. EXECUTABLE WRAPPERS REFUSED. Existing stored secrets stay locked. OpenVPN local material replacement uses a private versioned copy. CRL directory stays a live externally maintained revocation path, not a frozen copy.";wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.orange}
            NetworkSettingsModeButton{objectName:"vpnNativeReview";width:parent.width;height:28;visible:root.fields.length>0&&!root.reviewed;textOnly:true;bordered:true;labelText:"REVIEW";interactive:!root.busy&&!root.hold&&!root.choosingFile&&!worker.running;onTriggered:root.dispatch("review")}
            NetworkSettingsModeButton{objectName:"vpnNativeSave";width:parent.width;height:28;visible:root.reviewed;textOnly:true;bordered:true;labelText:"SAVE INACTIVE";interactive:!root.busy&&!root.hold;onTriggered:root.dispatch("save")}
            NetworkSettingsModeButton{width:parent.width;height:28;visible:root.reviewed;textOnly:true;bordered:true;labelText:"BACK TO FORM";interactive:!root.busy;onTriggered:root.cancelReview(false)}
            CancelButton{objectName:"vpnNativeCancelCheck";width:parent.width;height:28;visible:root.busy&&["read","review"].includes(root.operation);label:"CANCEL CHECK";onTriggered:root.cancelCheck()}
            CancelButton{objectName:"vpnNativeCancel";width:parent.width;height:28;label:"CANCEL";interactive:!root.busy;onTriggered:root.discard()}
            NetworkSettingsModeButton{width:parent.width;height:28;textOnly:true;bordered:true;labelText:"INSTALLED PROVIDER FORM // FALLBACK";interactive:!root.busy&&!root.hold&&!root.reviewed;onTriggered:{let selected=root.mode;let exact=root.receipt;root.discard();root.status="";root.fallback(selected,exact)}}
        }
    }
    NeonScrollBar{id:bar;flickable:form;geometryHost:root;geometryMode:"viewport";viewportHasEndpointClearance:true;x:form.width+(reservedExtent-width)/2;visible:form.contentHeight>form.height}
}
