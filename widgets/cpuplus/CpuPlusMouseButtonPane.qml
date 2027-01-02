import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.input
import "../../components"
import "../../services/input/MouseButtonProfilePolicy.js" as Policy

Item {
    id:root
    objectName:"cpuMouseButtonPane"
    signal backRequested()
    property bool panelVisible:visible
    // One stateful owner, with separate visual bays supplied by Apollo
    // Console. Standalone fixtures retain the original single-column mount.
    property Item controlsHost:null
    property Item profileHost:null
    property Item profileActionsHost:null
    function canLeave(){
        cancelLearn();
        if(dirty||pendingDocument){message="SAVE OR DISCARD DRAFT FIRST";return false;}
        return true;
    }
    property bool waylandInput:Qt.platform.pluginName.startsWith("wayland")
    readonly property string storagePath:Quickshell.dataDir+"/mouse-button-profiles-v1.json"
    property var groups:[]
    property string groupKey:""
    readonly property var group:groups.find(g=>g.key===groupKey)??null
    property string endpointId:""
    readonly property var endpoint:group?.endpoints?.find(e=>e.identifier===endpointId&&e.unique)??null
    property var document:Policy.initial()
    property var pendingDocument:null
    property string storeState:"loading"
    property var rows:[]
    property int selectedSlot:0
    property bool learning:false
    property var candidate:null
    property bool nativePending:false
    property bool nativeCaptureActive:false
    property bool nativeExited:false
    property bool nativeReturned:false
    property string nativeRaw:""
    property int nativeExitCode:-1
    property string message:"SELECT A PHYSICAL MOUSE AND EXACT ENDPOINT"
    property string queryState:"idle"
    // Read-only endpoint scan presentation; keep accepted packet and normal
    // process retirement separate from protected Learn / Save / Apply.
    property string endpointScanPhase:"idle"
    readonly property bool endpointScanBusy:scan.running||endpointScanPhase==="running"
    readonly property string reviewCode:Policy.preview(rows,group)
    readonly property bool savedProfile:!!document.profiles.find(p=>p.key===groupKey)&&!dirty
    readonly property var applyOwner:MouseButtonProfileApplyOwner
    readonly property bool applyReview:applyOwner.reviewMatches(groupKey,rows)
    readonly property var applyResult:applyOwner.result?.fingerprint===applyOwner.fingerprint(groupKey,rows)?applyOwner.result:null
    readonly property bool dirty:JSON.stringify(rows)!==JSON.stringify(document.profiles.find(p=>p.key===groupKey)?.rows??[])
    implicitHeight:body.implicitHeight
    function refresh(){
        if(endpointScanBusy||dirty||pendingDocument)return false;
        cancelLearn();groups=[];groupKey="";endpointId="";rows=[];queryState="reading";
        endpointScanPhase="running";scan.running=true;return true;
    }
    function selectGroup(key){
        if(!groups.some(g=>g.key===key&&g.unique)||dirty||learning||pendingDocument)return false;
        groupKey=key;endpointId="";candidate=null;rows=document.profiles.find(p=>p.key===key)?.rows??[];
        return true;
    }
    function selectEndpoint(id){
        if(learning||!group?.endpoints?.some(e=>e.unique&&e.identifier===id&&e.codes.length))return false;
        endpointId=id;candidate=null;return true;
    }
    function selectedRow(){return rows.find(r=>r.slot===selectedSlot)??null;}
    function beginLearn(){
        if(!panelVisible||!endpoint||!endpoint.codes.length||learning||nativePending)return false;
        candidate=null;learning=true;capture.forceActiveFocus();
        if(Number.isSafeInteger(endpoint.incarnation)&&endpoint.incarnation>0){
            nativePending=true;nativeCaptureActive=true;nativeExited=false;nativeReturned=false;nativeRaw="";nativeExitCode=-1;
            nativeWorker.command=["python3","-B","-I",Quickshell.shellPath("services/input/MouseButtonLearnBridge.py"),endpoint.identifier,String(endpoint.incarnation),endpoint.kind];
            nativeWorker.running=true;learnTimeout.interval=14000;
            message="NATIVE PHYSICAL LEARN // PRESS ONE CONTROL IN THE FOCUSED AREA";
        }else{learnTimeout.interval=10000;message="QT LEARN // PHYSICAL SOURCE NOT VERIFIED. ESC TO CANCEL.";}
        learnTimeout.restart();return true;
    }
    function cancelLearn(){learning=false;candidate=null;learnTimeout.stop();nativeCaptureActive=false;if(nativeWorker.running)nativeWorker.running=false;}
    function finishNative(){
        if(!nativePending||!nativeExited||!nativeReturned)return;
        nativePending=false;
        if(!nativeCaptureActive)return;
        nativeCaptureActive=false;
        let r;try{r=JSON.parse(nativeRaw);}catch(_){r=null;}
        if(nativeExitCode===0&&r?.status==="learned"&&endpoint?.incarnation===r.incarnation){
            observe(r.kind,r.code,"swaypx");return;
        }
        learning=false;learnTimeout.stop();message="NATIVE LEARN // "+String(r?.status??"unavailable").toUpperCase();
    }
    function observe(kind,code,source="qt-focused"){
        if(!learning||!panelVisible||!capture.activeFocus)return false;
        learning=false;learnTimeout.stop();
        const row={slot:selectedSlot,identifier:endpoint?.identifier??"",kind:kind,code:code,action:selectedRow()?.action??"none",source:source};
        if(!endpoint||endpoint.kind!==kind||!Policy.permitted(row,group)){candidate=null;message="EVENT NOT ADMITTED BY SELECTED ENDPOINT";return false;}
        if(!Policy.withRow(rows,row,group)){candidate=null;message="CONTROL ALREADY USED BY ANOTHER SLOT";return false;}
        candidate=row;message=source==="swaypx"?"COMPOSITOR VERIFIED PHYSICAL SOURCE // CONFIRM":"EVENT CODE OBSERVED // PHYSICAL SOURCE NOT VERIFIED";return true;
    }
    function acceptCandidate(){
        if(!candidate)return false;const next=Policy.withRow(rows,candidate,group);if(!next)return false;
        rows=next;candidate=null;message="LEARNED CANDIDATE // NOT APPLIED";return true;
    }
    function nextAction(){
        const row=selectedRow();if(!row)return false;
        const a=Policy.actions[(Policy.actions.indexOf(row.action)+1)%Policy.actions.length];
        const next=Policy.withRow(rows,Object.assign({},row,{action:a}),group);
        if(!next)return false;rows=next;return true;
    }
    function save(){
        if(!dirty||learning||pendingDocument||!["ready","empty"].includes(storeState)||!group||!rows.every(r=>Policy.permitted(r,group)))return false;
        const next=Policy.withProfile(document,groupKey,rows);if(!next)return false;
        pendingDocument=next;storeState="saving";profileFile.setText(JSON.stringify(next,null,2)+"\n");return true;
    }
    function restore(){cancelLearn();rows=document.profiles.find(p=>p.key===groupKey)?.rows??[];}
    Component.onCompleted:refresh()
    onPanelVisibleChanged:if(!panelVisible)cancelLearn()
    Timer{id:learnTimeout;interval:10000;repeat:false;onTriggered:{root.cancelLearn();root.message="LEARN TIMEOUT";}}
    Process{
        id:scan;running:false
        command:["python3","-B","-I",Quickshell.shellPath("services/input/MouseButtonInventory.py")]
        stdout:StdioCollector{onStreamFinished:{
            try{const value=JSON.parse(text);if(value.version!==1||value.status!=="ready"||!Array.isArray(value.groups))throw Error("inventory");root.groups=value.groups;root.queryState="ready";}
            catch(_){root.queryState="unavailable";root.groups=[];}
        }}
        onExited:(code,status)=>{
            if(code!==0||status!==0||root.queryState==="reading")root.queryState="unavailable";
            root.endpointScanPhase=code===0&&status===0&&root.queryState==="ready"?"success":"failure";
        }
    }
    Process{
        id:nativeWorker;running:false
        stdout:StdioCollector{onStreamFinished:{root.nativeRaw=text;root.nativeReturned=true;root.finishNative();}}
        onExited:(code,status)=>{root.nativeExitCode=code;root.nativeExited=true;root.finishNative();}
    }
    FileView{
        id:profileFile;path:root.storagePath;atomicWrites:true;watchChanges:false;printErrors:false
        onLoaded:{if(root.pendingDocument)return;const value=Policy.parse(text());if(value){root.document=value;root.storeState="ready";if(!root.dirty)root.restore();}else root.storeState="error";}
        onLoadFailed:error=>{root.storeState=error===FileViewError.FileNotFound?"empty":"error";}
        onSaved:{if(root.pendingDocument){root.document=root.pendingDocument;root.pendingDocument=null;root.storeState="ready";root.message="PROFILE SAVED // NOT APPLIED";}}
        onSaveFailed:error=>{root.pendingDocument=null;root.storeState="error";root.message="PROFILE SAVE FAILED";}
    }
    Column{
        id:body;width:root.width;spacing:5
        Column{
        id:catalog
        objectName:"cpuMouseButtonCatalog"
        width:parent.width;spacing:5
        BackDaggerButton{objectName:"cpuMouseButtonBack";width:parent.width;height:28;Accessible.name:"BACK TO MOUSE";onBackRequested:if(root.canLeave())root.backRequested()}
        GohuText{width:parent.width;text:"BUTTONS // SELECT DEVICE";color:Colors.cyan;font.pixelSize:12;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:root.queryState==="ready"?(root.groups.length+" PHYSICAL MOUSE GROUPS"):root.queryState.toUpperCase();color:Colors.white;font.pixelSize:10}
        Repeater{model:root.groups;delegate:ActionButton{
            required property var modelData;objectName:"cpuMouseGroup_"+modelData.key;width:catalog.width;height:32;label:modelData.name;labelMinimumPixelSize:7;labelFontSizeMode:Text.HorizontalFit
            selected:root.groupKey===modelData.key;available:modelData.unique&&!root.dirty&&["ready","empty"].includes(root.storeState);onLeftClicked:root.selectGroup(modelData.key)
        }}
        GohuText{visible:!!root.group;width:parent.width;text:"EXACT SWAY ENDPOINT // SELECT BEFORE LEARNING";color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
        Repeater{model:root.group?.endpoints??[];delegate:ActionButton{
            required property var modelData;objectName:"cpuMouseEndpoint_"+modelData.identifier;width:catalog.width;height:34;label:modelData.name+" // "+modelData.kind+(modelData.unique?(modelData.incarnation>0?" // NATIVE":""):" // AMBIGUOUS");labelMinimumPixelSize:7;labelFontSizeMode:Text.HorizontalFit
            selected:root.endpointId===modelData.identifier;available:modelData.unique&&modelData.codes.length>0&&!root.learning;onLeftClicked:root.selectEndpoint(modelData.identifier)
        }}
        GohuText{width:parent.width;text:"SELECT CONTROL SLOT";color:Colors.cyan;font.pixelSize:10}
        Grid{
            width:parent.width;columns:Math.max(1,Math.floor(width/76));spacing:3
            Repeater{model:Policy.slots;delegate:ModeButton{
                required property int index;required property string modelData;objectName:"cpuMouseSlot_"+index
                width:(catalog.width-(parent.columns-1)*parent.spacing)/parent.columns;height:25;textOnly:true;labelText:modelData
                selected:root.selectedSlot===index;enabled:!!root.group&&!root.learning&&!root.pendingDocument;onTriggered:{root.selectedSlot=index;root.candidate=null;}
            }}
        }
        }
        Column{
        id:controls
        objectName:"cpuMouseButtonControls"
        parent:root.controlsHost??body
        width:parent.width;spacing:5
        GohuText{width:parent.width;text:"BUTTONS // CONFIGURE CONTROL";color:Colors.cyan;font.pixelSize:12;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:root.group?.name??"SELECT A PHYSICAL MOUSE IN THE CATALOG";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:root.endpoint?.name??"SELECT AN EXACT ENDPOINT";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
        LoadingActionButton {
            objectName:"cpuMouseButtonRefresh";width:parent.width;height:30;label:"REFRESH ENDPOINTS"
            loadingPhase:root.endpointScanBusy?"running":root.endpointScanPhase
            unavailableOpacity:root.endpointScanBusy?1:.34
            available:!root.endpointScanBusy&&!root.dirty&&!root.pendingDocument
            onLeftClicked:root.refresh()
        }
        GohuText{width:parent.width;text:Policy.slots[root.selectedSlot]+" // "+(root.selectedRow()?root.selectedRow().kind+" "+root.selectedRow().code:"UNLEARNED");color:Colors.white;font.pixelSize:11;wrapMode:Text.Wrap}
        ActionButton{objectName:"cpuMouseButtonLearn";width:parent.width;height:32;label:root.endpoint?.incarnation>0?"LEARN PHYSICAL CONTROL":"LEARN ONE CONTROL";available:!!root.endpoint&&!root.learning&&!root.nativePending&&!root.pendingDocument;onLeftClicked:root.beginLearn()}
        FocusScope{
            id:capture;objectName:"cpuMouseButtonCapture";width:parent.width;height:(root.learning||root.candidate?.source==="swaypx")?58:0;visible:height>0;focus:false
            onActiveFocusChanged:if(!activeFocus&&root.learning){root.cancelLearn();root.message="LEARN CANCELED ON FOCUS LOSS";}
            Keys.onShortcutOverride:event=>{if(root.learning||root.candidate?.source==="swaypx")event.accepted=true;}
            Keys.onPressed:event=>{
                if(!root.learning){if(root.candidate?.source==="swaypx"){event.accepted=true;if(event.key===Qt.Key_Escape)root.cancelLearn();}return;}event.accepted=true;if(event.isAutoRepeat)return;
                if(event.key===Qt.Key_Escape){root.cancelLearn();return;}
                if(root.nativeCaptureActive)return;
                if(event.modifiers!==Qt.NoModifier){root.cancelLearn();root.message="ONLY ONE UNMODIFIED CONTROL";return;}
                root.observe("keyboard",Policy.keyboardCode(event.nativeScanCode,root.waylandInput));
            }
            Rectangle{anchors.fill:parent;color:Colors.dark;border.color:Colors.yellow;border.width:1}
            GohuText{anchors.centerIn:parent;width:parent.width-6;text:root.learning?"PRESS SIDE BUTTON HERE\nESC // CANCEL":"PHYSICAL CONTROL OBSERVED\nCONFIRM OR ESC";horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap;color:Colors.yellow;font.pixelSize:10}
            MouseArea{anchors.fill:parent;acceptedButtons:Qt.AllButtons;onPressed:mouse=>{mouse.accepted=true;if(!root.nativeCaptureActive)root.observe("pointer",Policy.pointerCode(mouse.button));}}
        }
        ActionButton{objectName:"cpuMouseButtonAccept";visible:!!root.candidate;width:parent.width;height:visible?34:0;label:"CONFIRM CANDIDATE "+(root.candidate?.code??"");onLeftClicked:root.acceptCandidate()}
        ActionButton{objectName:"cpuMouseButtonAction";width:parent.width;height:32;label:"ACTION // "+(root.selectedRow()?.action??"none").toUpperCase();available:!!root.selectedRow()&&!root.learning&&!root.pendingDocument;onLeftClicked:root.nextAction()}
        ActionButton{width:parent.width;height:28;label:"CLEAR SLOT";available:!!root.selectedRow()&&!root.learning&&!root.pendingDocument;onLeftClicked:root.rows=root.rows.filter(r=>r.slot!==root.selectedSlot)}
        GohuText{width:parent.width;text:root.message;color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:"Hardware DPI and firmware triple-click are separate. No hardware backend verified; those may produce no independent event.";color:Colors.orange;font.pixelSize:10;wrapMode:Text.Wrap}
        }
        Column{
        id:profile
        objectName:"cpuMouseButtonProfile"
        parent:root.profileHost??body
        width:parent.width;spacing:5
        GohuText{width:parent.width;text:"BUTTONS // PROFILE & APPLY";color:Colors.cyan;font.pixelSize:12;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:"REVIEW ONLY // NO AUTO APPLY OR RELOAD. NATIVE RECEIPT CONFIRMS SOURCE AT LEARN TIME; QT FALLBACK DOES NOT.";color:Colors.orange;font.pixelSize:10;wrapMode:Text.Wrap}
        TextEdit{width:parent.width;height:Math.max(0,contentHeight);readOnly:true;selectByMouse:true;wrapMode:TextEdit.Wrap;color:Colors.white;font.pixelSize:10;text:root.reviewCode||"NO ADMITTED ACTIONS"}
        GohuText{width:parent.width;text:"INSTALL ONLY THE SAVED PROFILE // NO AUTOMATIC SWAY RELOAD. EXISTING OR UNINSPECTABLE KEYBINDS REFUSE.";color:Colors.orange;font.pixelSize:10;wrapMode:Text.Wrap}
        GohuText{visible:root.applyReview;width:parent.width;text:root.applyOwner.review?.changes?(root.applyOwner.review?.count+" BINDINGS // CONFIG CHANGE VALIDATED"):"NO CONFIG CHANGE REQUIRED";color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
        TextEdit{visible:root.applyReview;width:parent.width;height:visible?contentHeight:0;readOnly:true;selectByMouse:true;wrapMode:TextEdit.Wrap;color:Colors.white;font.pixelSize:9;text:root.applyReview?root.applyOwner.review?.fragment:""}
        TextEdit{visible:!!root.applyResult?.backup;width:parent.width;height:visible?contentHeight:0;readOnly:true;selectByMouse:true;wrapMode:TextEdit.Wrap;color:Colors.white;font.pixelSize:9;text:root.applyResult?.backup??""}
        GohuText{width:parent.width;visible:!!root.applyResult;text:root.applyResult?.status==="installed"?"CONFIG INSTALLED // BACKUP RETAINED // RELOAD OR NEXT LOGIN REQUIRED":root.applyResult?.status==="unchanged"?"CONFIG ALREADY MATCHES":("APPLY REFUSED // "+(root.applyResult?.reason??""));color:root.applyResult?.status==="refused"?Colors.orange:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
        }
        Column{
        id:profileActions
        objectName:"cpuMouseButtonProfileActions"
        parent:root.profileActionsHost??body
        width:parent.width;spacing:5
        GohuText{width:parent.width;text:root.dirty?"UNSAVED DRAFT":root.savedProfile?"SAVED PROFILE":"NO SAVED PROFILE";color:root.dirty?Colors.yellow:Colors.white;font.pixelSize:10}
        Row{
            width:parent.width;spacing:5
        ActionButton{objectName:"cpuMouseButtonSave";width:Math.max(1,(parent.width-parent.spacing)/2);height:32;label:root.storeState==="saving"?"SAVING":"SAVE PROFILE";available:root.dirty&&!root.learning&&!root.pendingDocument&&["ready","empty"].includes(root.storeState);onLeftClicked:root.save()}
        ActionButton{objectName:"cpuMouseButtonDiscard";width:Math.max(1,(parent.width-parent.spacing)/2);height:28;label:"DISCARD DRAFT";available:root.dirty&&!root.pendingDocument;onLeftClicked:root.restore()}
        }
        Rectangle{width:parent.width;height:1;color:Colors.red}
        ActionButton{objectName:"cpuMouseApplyPrepare";width:parent.width;height:32;label:root.applyOwner.busy?"CHECKING CONFIG":"REVIEW APPLY";available:root.savedProfile&&!!root.group&&!root.learning&&!root.applyOwner.busy;onLeftClicked:root.applyOwner.prepare(root.groupKey,root.rows)}
        ActionButton{objectName:"cpuMouseApplyConfirm";visible:root.applyReview&&root.applyOwner.review?.changes;width:parent.width;height:visible?34:0;label:"CONFIRM INSTALL FOR NEXT LOGIN";accentColor:Colors.orange;available:root.savedProfile&&!root.applyOwner.busy;onLeftClicked:root.applyOwner.confirm(root.groupKey,root.rows)}
        CancelButton{ keyboardActivationSignal: "leftClicked";visible:root.applyReview;width:parent.width;height:visible?28:0;label:"CANCEL REVIEW";onLeftClicked:root.applyOwner.cancel()}
        }
    }
}
