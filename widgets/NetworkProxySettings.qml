import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Explicit text-only PAC authoring. Nothing evaluates, fetches or applies
// a script here; the existing exact NetworkManager profile owns Save.
Column {
    id:root
    required property var profile
    required property var owner
    property var draft:({})
    signal edited(var replacement)
    spacing:5
    readonly property int byteLimit:1048576
    property bool urlReplace:false
    property bool scriptReplace:false
    property bool confirmDisable:false
    property string notice:""
    property bool applying:false
    property bool ready:false
    property string lastAccepted:""
    property var loadedReceipt:null
    property var readingReceipt:null
    property var pickerReceipt:null
    property bool pickerPending:false
    property bool pickerExited:false
    property bool pickerOutputSeen:false
    property bool pickerExitOk:false
    property string pickerOutput:""
    property string pickerFrame:""
    readonly property bool supported:profile?.proxy?.editable===true
    function has(key){return Object.prototype.hasOwnProperty.call(draft??{},key)}
    function option(key,fallback){return has(key)?draft[key]:(profile?.proxy?.[key]??fallback)}
    readonly property int method:Number(option("method",0))
    onMethodChanged:if(pickerPending)cancelFilePicker()
    readonly property bool bluetooth:profile?.type==="bluetooth"
    readonly property bool showPacDetails:!bluetooth||method===1
    onShowPacDetailsChanged:if(ready){if(showPacDetails&&visible)Qt.callLater(()=>ensureLoaded());else cancelFilePicker();}
    readonly property bool urlEditable:supported&&(profile?.proxy?.pacUrlEditable!==false||urlReplace)
    readonly property bool scriptEditable:supported&&(profile?.proxy?.pacScriptEditable!==false||scriptReplace)
    readonly property bool hasExistingScript:profile?.proxy?.pacScriptConfigured===true
    readonly property bool scriptReady:scriptEditable&&(has("pacScript")||!hasExistingScript||scriptReplace||!!loadedReceipt)
    function same(a,b){return !!a&&!!b&&a.id===b.id&&a.version===b.version&&a.path===b.path&&a.owner===b.owner}
    function receipt(p){return p?{id:p.id,version:p.version,path:p.path,owner:p.owner}:null}
    function utf8Size(s){
        if(typeof s!=="string")return -1;
        let bytes=0;
        for(let i=0;i<s.length;i++){const c=s.charCodeAt(i);if(c===0)return -1;
            if(c<0x80)bytes++;else if(c<0x800)bytes+=2;
            else if(c>=0xD800&&c<=0xDBFF){const n=s.charCodeAt(++i);if(!(n>=0xDC00&&n<=0xDFFF))return -1;bytes+=4;}
            else if(c>=0xDC00&&c<=0xDFFF)return -1;else bytes+=3;
            if(bytes>byteLimit)return bytes;
        }return bytes;
    }
    function safeUrl(s){
        if(s==="")return true;
        return typeof s==="string"&&s.length<=1024&&/^https?:\/\/[^\s\/?#@]+(?:\/[^\s?#]*)?$/.test(s)&&!/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2060-\u206f]/.test(s);
    }
    readonly property bool valid:(!has("pacUrl")||safeUrl(draft.pacUrl))
        &&(!has("pacScript")||(utf8Size(draft.pacScript)>=0&&utf8Size(draft.pacScript)<=byteLimit&&(draft.pacScript===""||draft.pacScript.includes("FindProxyForURL"))))
    function patch(changes){if(!supported)return false;edited(Object.assign({},draft??{},changes));return true}
    function applyText(value){applying=true;lastAccepted=value;script.text=value;applying=false;}
    function cancelFilePicker(){if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);if(picker.running)picker.running=false;pickerPending=false;pickerOutput="";pickerFrame="";pickerReceipt=null;pickerDeadline.stop();}
    function reset(){
        cancelFilePicker();
        readingReceipt=null;loadedReceipt=null;urlReplace=false;scriptReplace=false;confirmDisable=false;notice="";
        applyText(has("pacScript")?draft.pacScript:"");
        url.text=String(option("pacUrl",""));
        if(visible)Qt.callLater(()=>ensureLoaded());
    }
    onProfileChanged:if(ready)Qt.callLater(()=>reset())
    onVisibleChanged:if(ready){if(visible)Qt.callLater(()=>ensureLoaded());else cancelFilePicker();}
    function ensureLoaded(){
        if(!visible||!showPacDetails||!profile||!supported||!hasExistingScript||has("pacScript")||scriptReplace||profile.proxy?.pacScriptEditable===false||same(loadedReceipt,receipt(profile))||readingReceipt||owner.busy)return false;
        readingReceipt=receipt(profile);notice="READING SAVED PAC SOURCE…";
        if(!owner.readProxy(profile)){readingReceipt=null;notice="PAC SOURCE READ REFUSED";return false;}
        return true;
    }
    Connections{
        target:root.owner
        function onSettled(ok,result,action){
            if(action!=="read-proxy"||!root.readingReceipt)return;
            const request=root.readingReceipt;root.readingReceipt=null;
            if(!root.same(request,root.receipt(root.profile))||!root.visible)return;
            const r=result?.proxyDetails,n=root.utf8Size(r?.pacScript);
            if(!ok||r?.id!==request.id||r?.version!==request.version||n<0||n>root.byteLimit){root.notice="SAVED PAC SOURCE UNAVAILABLE // PRESERVED";return;}
            root.loadedReceipt=request;
            if(!root.has("pacScript")&&!root.scriptReplace)root.applyText(r.pacScript);
            root.notice="SAVED PAC SOURCE LOADED // NO EXECUTION";
        }
    }
    function selectMethod(v){
        if(!supported||method===v)return;
        const urlConfigured=has("pacUrl")?!!draft.pacUrl:!!profile?.proxy?.pacUrlConfigured||!!profile?.proxy?.pacUrl;
        const scriptConfigured=has("pacScript")?!!draft.pacScript:hasExistingScript;
        if(v===0&&(urlConfigured||scriptConfigured)){confirmDisable=true;return;}
        patch({method:v});
    }
    function clearForNone(){
        if(!confirmDisable)return;
        confirmDisable=false;urlReplace=true;scriptReplace=true;url.text="";applyText("");
        patch({method:0,pacUrl:"",pacScript:""});
    }
    function editUrl(value){
        if(!urlEditable)return;
        patch(value?{method:1,pacUrl:value}:{pacUrl:value});
    }
    function editScript(value){
        if(applying||!scriptReady)return;
        const n=utf8Size(value);
        if(n<0||n>byteLimit){applyText(lastAccepted);notice="PAC SCRIPT LIMIT // 1 MiB UTF-8";return;}
        lastAccepted=value;patch(value?{method:1,pacScript:value}:{pacScript:value});
    }
    function requestImport(){
        if(!visible||!scriptEditable||pickerPending||picker.running||owner.busy||!profile)return false;
        pickerReceipt=receipt(profile);pickerPending=true;pickerExited=false;pickerOutputSeen=false;pickerExitOk=false;pickerOutput="";
        notice="CHOOSE A LOCAL PAC SCRIPT";pickerDeadline.restart();
        const exact=pickerReceipt;
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:"SELECT LOCAL PAC SCRIPT",extensions:[]},
            urls=>{if(!visible||!showPacDetails||!scriptEditable||!same(exact,receipt(profile))||pickerReceipt!==exact||owner.busy){cancelFilePicker();return;}pickerFrame=JSON.stringify({uri:urls[0]})+"\n";picker.running=true;},
            ()=>{cancelFilePicker();notice="IMPORT CANCELLED // NO CHANGES";});
        if(!admitted){cancelFilePicker();notice="FILE PICKER UNAVAILABLE";}
        return admitted;
    }
    function finishImport(){
        if(!pickerPending||!pickerExited||!pickerOutputSeen)return;
        const rcp=pickerReceipt;pickerDeadline.stop();pickerPending=false;pickerReceipt=null;
        let r=null;try{r=JSON.parse(pickerOutput);}catch(_){}pickerOutput="";
        if(!same(rcp,receipt(profile))||!visible)return;
        if(!pickerExitOk||r?.ok!==true){notice=r?.code==="CANCELLED"?"IMPORT CANCELLED // NO CHANGES":"IMPORT REFUSED // LOCAL UTF-8 FILE REQUIRED";return;}
        const n=utf8Size(r.script);
        if(n<0||n>byteLimit||n!==r.bytes){notice="IMPORT REFUSED // EXACT TEXT LIMIT";return;}
        scriptReplace=true;applyText(r.script);patch(r.script?{method:1,pacScript:r.script}:{pacScript:""});notice="LOCAL SCRIPT LOADED // REVIEW AND SAVE";
    }
    Timer{id:pickerDeadline;interval:180000;repeat:false;onTriggered:{root.cancelFilePicker();root.notice="IMPORT TIMED OUT // NO CHANGES";}}
    Process{
        id:picker;objectName:"networkPacSelectionWorker";command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/pac_script_picker.py"),"--inspect-stdin"]
        stdinEnabled:true
        onStarted:{if(root.pickerFrame){write(root.pickerFrame);root.pickerFrame="";}else running=false;}
        stdout:StdioCollector{onStreamFinished:{if(root.pickerPending){root.pickerOutput=text;root.pickerOutputSeen=true;root.finishImport();}}}
        onExited:(code,status)=>{if(root.pickerPending){root.pickerExitOk=code===0&&status===0;root.pickerExited=true;root.finishImport();}}
    }
    Component.onCompleted:{ready=true;reset()}
    Component.onDestruction:{cancelFilePicker();lastAccepted="";}
    NetworkHashText{width:parent.width;visible:!root.supported;text:"PROXY METHOD NOT SUPPORTED HERE // EXISTING SETTINGS PRESERVED";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{width:parent.width;text:"PROXY METHOD";font.pixelSize:9;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkProfileProxyMethodCombo";width:parent.width;height:27;implicitWidth:parent.width;model:[{id:0,label:"None"},{id:1,label:root.bluetooth?"Automatic":"Automatic (PAC)"}];textRole:"label";enabled:root.supported;currentIndex:root.method===1?1:root.method===0?0:-1;onActivated:i=>root.selectMethod(i===1?1:0)}
    Column{width:parent.width;spacing:3;visible:root.confirmDisable
        NetworkHashText{width:parent.width;text:"Disabling proxy clears saved PAC URL and script. Confirm the local draft change; Save is still required.";font.pixelSize:10;color:Colors.yellow;wrapMode:Text.Wrap}
        Row{width:parent.width;height:28;spacing:4
            CancelButton{objectName:"networkProxyDisableCancel";width:(parent.width-4)/2;height:28;label:"CANCEL";onTriggered:root.confirmDisable=false}
            NetworkSettingsModeButton{objectName:"networkProxyDisableConfirm";width:(parent.width-4)/2;height:28;textOnly:true;bordered:true;labelText:"CLEAR PAC / NONE";onTriggered:root.clearForNone()}
        }
    }
    Column{objectName:"networkProxyPacDetails";width:parent.width;spacing:5;visible:root.showPacDetails
    StarCheckModeButton{objectName:"networkProfileProxyBrowser";width:parent.width;height:28;textOnly:true;bordered:true;selected:root.option("browserOnly",false)===true;labelText:"Browser only";interactive:root.supported;opacity:interactive?1:.45;onTriggered:root.patch({browserOnly:!selected})}
    NetworkHashText{width:parent.width;text:"PAC URL (HTTP / HTTPS)";font.pixelSize:9;color:Colors.cyan}
    NetworkSettingsModeButton{objectName:"networkPacReplaceUrl";visible:root.supported&&!root.urlEditable;width:parent.width;height:27;textOnly:true;bordered:true;labelText:"REPLACE UNDISPLAYABLE SAVED URL";onTriggered:{root.urlReplace=true;url.forceActiveFocus()}}
    Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:url.activeFocus?Colors.magenta:Colors.rose
        ApolloTextInput{id:url;objectName:"networkProfilePacUrlInput";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;maximumLength:1024;selectByMouse:true;enabled:root.urlEditable;Accessible.name:"PAC URL";onTextEdited:root.editUrl(text)}
    }
    NetworkHashText{width:parent.width;visible:root.method===0&&root.supported;text:"Typing a URL or script selects Automatic in the draft.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    Row{width:parent.width;height:28;spacing:4
        NetworkHashText{width:Math.max(0,parent.width-importButton.width-4);height:parent.height;text:"PAC SCRIPT";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        NetworkSettingsModeButton{id:importButton;objectName:"networkPacImport";width:Math.min(170,parent.width*.63);height:parent.height;textOnly:true;bordered:true;labelText:root.pickerPending?"CHOOSING…":"IMPORT SCRIPT FROM FILE";preferredLabelFontSize:9;interactive:root.scriptEditable&&!root.pickerPending&&!root.owner.busy;opacity:interactive?1:.45;onTriggered:root.requestImport()}
    }
    NetworkSettingsModeButton{objectName:"networkPacReplaceScript";visible:root.supported&&!root.scriptEditable;width:parent.width;height:27;textOnly:true;bordered:true;labelText:"REPLACE UNAVAILABLE SAVED SCRIPT";onTriggered:{root.scriptReplace=true;root.applyText("");script.forceActiveFocus();}}
    NetworkSettingsModeButton{objectName:"networkPacLoadScript";visible:root.scriptEditable&&root.hasExistingScript&&!root.scriptReady;width:parent.width;height:27;textOnly:true;bordered:true;labelText:root.readingReceipt?"READING SAVED SOURCE…":"LOAD SAVED PAC SOURCE";interactive:!root.owner.busy&&!root.readingReceipt;onTriggered:root.ensureLoaded()}
    Rectangle{
        width:parent.width;height:Math.max(140,Math.min(220,parent.width*.62));color:Colors.black;border.width:1;border.color:script.activeFocus?Colors.magenta:Colors.rose
        Flickable{
            id:sourceView;anchors.fill:parent;anchors.margins:5;anchors.rightMargin:5+(bar.visible?bar.reservedExtent:0);clip:true;boundsBehavior:Flickable.StopAtBounds
            contentWidth:width;contentHeight:Math.max(height,script.contentHeight+6)
            ApolloTextEdit{id:script;objectName:"networkProfilePacScript";width:sourceView.width;height:Math.max(sourceView.height,contentHeight+6);color:Colors.white;font.family:"GohuFont 11 Nerd Font Mono";font.pixelSize:11;textFormat:TextEdit.PlainText;wrapMode:TextEdit.WrapAnywhere;selectByMouse:true;readOnly:!root.scriptReady||root.owner.busy
                Accessible.name:"PAC script source";onTextChanged:root.editScript(text)}
        }
        NeonScrollBar{id:bar;flickable:sourceView;geometryHost:parent;visible:sourceView.contentHeight>sourceView.height;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.cyan;handleColor:Colors.rose}
    }
    NetworkHashText{width:parent.width;text:!root.valid?"PAC draft needs a valid HTTP(S) URL and FindProxyForURL in nonempty script.":(root.notice||"TEXT ONLY // 1 MiB UTF-8 MAX // SAVE EXPLICITLY");font.pixelSize:9;color:root.valid?Colors.cyan:Colors.yellow;wrapMode:Text.Wrap;textFormat:Text.PlainText}
    }
}
