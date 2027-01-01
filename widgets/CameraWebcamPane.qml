import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id:pane
    objectName:"cameraWebcamPane"
    required property var cameraOwner
    readonly property bool settingsOpen:cameraOwner.cameraSettingsOpen||deviceCombo.popup.visible||timerCombo.popup.visible
    readonly property string frameUri:previewImage.source.toString()
    property string qrText:""
    property string notice:"CAMERA OFF // SELECT DEVICE, THEN START PREVIEW"
    property string helperMode:""
    property bool fixtureRunning:false
    property bool workerLive:false
    property int workerGeneration:0
    readonly property bool helperRunning:workerLive||fixtureRunning
    property int generation:0
    property int remaining:0
    property var intent:null
    readonly property bool selected:cameraOwner.webcamDevices.includes(cameraOwner.webcamDevice)
    readonly property bool toolsReady:cameraOwner.statusReport?.ffmpeg===true
    readonly property bool qrReady:cameraOwner.statusReport?.qrDecoder===true
    readonly property bool webcamRecording:cameraOwner.recording&&cameraOwner.recordingMode==="webcam"
    readonly property bool actionable:selected&&toolsReady&&!cameraOwner.busy&&!cameraOwner.recording
    function stopHelper(){
        generation++;
        previewImage?.clear();
        if(fixtureRunning){cameraOwner.previewTestTransport.stop();fixtureRunning=false;helperMode="";return;}
        if(workerLive)worker.running=false;
        else helperMode="";
    }
    function openSettings(page="main"){cameraOwner.openCameraSettings(page);}
    function cancelContext(){if(cameraOwner.cameraSettingsOpen){cameraOwner.closeCameraSettings();return true;}if(intent){cancel();notice="COUNTDOWN CANCELED";return true;}return false;}
    function cancel(){
        countdown.stop();remaining=0;intent=null;
    }
    function resetDevice(){
        cancel();stopHelper();qrText="";
        notice="CAMERA OFF // START PREVIEW OR CAPTURE";
    }
    function receive(line,token){
        if(token!==generation||!visible||!cameraOwner.menuOpen||cameraOwner.activeView!=="webcam")return;
        let data;try{data=JSON.parse(line)}catch(e){return;}
        if(data.event==="frame"&&helperMode==="preview"&&typeof data.jpeg==="string"&&data.jpeg.length<=700000&&/^[A-Za-z0-9+/=]+$/.test(data.jpeg)){
            previewImage.submit("data:image/jpeg;base64,"+data.jpeg);
        }else if(data.event==="qr"&&helperMode==="qr"&&typeof data.text==="string"&&data.text.length<=4096){
            qrText=data.text;notice="QR TEXT FOUND // COPY EXPLICITLY";
        }else if(data.event==="error"&&typeof data.reason==="string"){
            previewImage.clear();notice=data.reason.slice(0,160);
        }
    }
    function launchHelper(mode){
        if(!actionable||helperRunning||!selected||(mode==="qr"&&!qrReady))return false;
        helperMode=mode;
        const token=++generation;
        notice=mode==="preview"?"OPENING CAMERA...":"SCANNING ONE LOCAL FRAME...";
        if(cameraOwner.previewTestTransport){
            fixtureRunning=true;
            cameraOwner.previewTestTransport.start(mode,cameraOwner.webcamDevice,line=>pane.receive(line,token),()=>{
                if(token===generation){fixtureRunning=false;helperMode="";if(intent)dispatch();}
            });return true;
        }
        worker.command=["python3","-I","-B",Quickshell.shellPath("scripts/camera/camera_preview.py"),mode,"--device",cameraOwner.webcamDevice];
        workerGeneration=token;workerLive=true;worker.running=true;return true;
    }
    function chooseMode(mode){
        if(webcamRecording||cameraOwner.busy)return;
        cancel();qrText="";
        cameraOwner.webcamMode=mode;
        if(mode==="qr"&&helperMode==="preview")stopHelper();
        if(mode==="qr")notice=qrReady?"QR MODE // SCAN EXPLICITLY":"QR DECODER MISSING // FEDORA zbar-libs";
    }
    function trigger(){
        if(webcamRecording){cameraOwner.stopRecording();return;}
        if(intent){cancel();notice="COUNTDOWN CANCELED";return;}
        if(!actionable||(cameraOwner.webcamMode==="qr"&&!qrReady))return;
        intent={mode:cameraOwner.webcamMode,device:cameraOwner.webcamDevice};
        remaining=cameraOwner.webcamCountdown;
        if(remaining>0){countdown.start();return;}
        retireAndDispatch();
    }
    function retireAndDispatch(){
        if(helperRunning){stopHelper();if(helperRunning)return;}
        dispatch();
    }
    function dispatch(){
        const q=intent;intent=null;remaining=0;
        if(!q||!actionable||!cameraOwner.menuOpen||cameraOwner.activeView!=="webcam"||q.device!==cameraOwner.webcamDevice||q.mode!==cameraOwner.webcamMode)return;
        if(q.mode==="photo")cameraOwner.webcamPhoto();
        else if(q.mode==="video")cameraOwner.startRecording("webcam");
        else {qrText="";launchHelper("qr");}
    }
    Connections{target:cameraOwner;function onWebcamDeviceChanged(){pane.resetDevice()}}
    Component.onDestruction:{cancel();stopHelper();qrText="";}
    Timer{id:countdown;interval:1000;repeat:true;onTriggered:{
        if(!pane.intent||pane.intent.device!==cameraOwner.webcamDevice||pane.intent.mode!==cameraOwner.webcamMode){pane.cancel();return;}
        if(--pane.remaining<=0){stop();pane.retireAndDispatch();}
    }}
    Process{
        id:worker;running:false
        stdout:SplitParser{onRead:line=>pane.receive(String(line),pane.workerGeneration)}
        onExited:(code,status)=>{
            previewImage.clear();
            if(pane.helperMode==="preview"&&pane.notice.startsWith("LIVE"))pane.notice="PREVIEW STOPPED";
            pane.helperMode="";pane.workerLive=false;
            if(pane.intent&&pane.remaining===0)pane.dispatch();
        }
    }
    Row{
        id:deviceRow;anchors{left:parent.left;right:parent.right;top:parent.top} height:32;spacing:6
        SoulCanvasCombo{
            id:deviceCombo;objectName:"cameraWebcamDevice";property bool menuKeyboardInputOwned:true;width:Math.max(0,parent.width-previewButton.width-parent.spacing);height:parent.height;implicitWidth:width;implicitHeight:height
            model:cameraOwner.webcamDevices
            currentIndex:cameraOwner.webcamDevices.indexOf(cameraOwner.webcamDevice)
            displayText:pane.selected?currentText:"SELECT CAMERA DEVICE"
            enabled:!cameraOwner.recording&&!cameraOwner.busy
            onActivated:index=>cameraOwner.selectWebcamDevice(String(textAt(index)))
        }
        ModeButton{
            id:previewButton;objectName:"cameraWebcamPreview";width:Math.min(135,parent.width*.43);height:parent.height
            bordered:true;textOnly:true;labelText:pane.helperMode==="preview"?"STOP PREVIEW":"START PREVIEW";labelFontSize:10
            interactive:pane.helperMode==="preview"||pane.actionable&&!pane.helperRunning&&!pane.intent
            opacity:interactive?1:.45
            onTriggered:if(pane.helperMode==="preview"){pane.cancel();pane.stopHelper();pane.notice="PREVIEW STOPPED";}else pane.launchHelper("preview")
        }
    }
    Rectangle{
        id:previewWell;anchors{left:parent.left;right:parent.right;top:deviceRow.bottom;bottom:statusRow.top;topMargin:5;bottomMargin:5}
        color:Colors.black;border.width:1;border.color:Colors.cyan;clip:true
        CameraPreviewFrames{
            id:previewImage;anchors.fill:parent;anchors.margins:1
            onFramePresented:if(pane.helperMode==="preview")pane.notice="LIVE LOCAL PREVIEW // NOT RECORDING"
        }
        Item{
            objectName:"cameraCompositionGuidelines"
            width:previewImage.paintedWidth;height:previewImage.paintedHeight;anchors.centerIn:parent
            visible:cameraOwner.webcamGuideLines&&previewImage.status===Image.Ready;opacity:.7
            Repeater{model:2;Rectangle{required property int index;x:parent.width*(index+1)/3;y:0;width:1;height:parent.height;color:Colors.white}}
            Repeater{model:2;Rectangle{required property int index;y:parent.height*(index+1)/3;x:0;height:1;width:parent.width;color:Colors.white}}
        }
        GohuText{anchors.centerIn:parent;width:parent.width-12;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap;font.pixelSize:15;color:Colors.cyan
            visible:!pane.frameUri&&!pane.qrText;text:!pane.toolsReady?"FFMPEG UNAVAILABLE":!cameraOwner.webcamDevices.length?"NO CAMERA DEVICE AVAILABLE":pane.webcamRecording?"RECORDING // STOP TO SAVE":pane.helperRunning?pane.notice:"CAMERA OFF"}
        GohuText{objectName:"cameraWebcamCountdownReadout";anchors.centerIn:parent;visible:pane.remaining>0;text:String(pane.remaining);font.pixelSize:Math.min(64,parent.height/3);color:Colors.yellow}
        Column{visible:pane.qrText.length>0;anchors.fill:parent;anchors.margins:8;spacing:5
            GohuText{width:parent.width;text:"QR TEXT // NOT OPENED";font.pixelSize:12;color:Colors.cyan}
            TextEdit{id:qrResult;objectName:"cameraQrResult";width:parent.width;height:Math.max(20,parent.height-65);readOnly:true;selectByMouse:true;wrapMode:TextEdit.Wrap;textFormat:TextEdit.PlainText;text:pane.qrText;color:Colors.white;clip:true}
            ModeButton{objectName:"cameraQrCopy";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"COPY QR TEXT";onTriggered:{qrResult.selectAll();qrResult.copy();pane.notice="QR TEXT COPIED";}}
        }
    }
    GohuText{
        id:statusRow;anchors{left:parent.left;right:parent.right;bottom:controls.top;bottomMargin:4}
        height:22;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;font.pixelSize:10;color:Colors.cyan;text:pane.remaining>0?"COUNTDOWN // CLICK SHUTTER TO CANCEL":pane.notice
    }
    Item{
        id:controls;anchors{left:parent.left;right:parent.right;bottom:parent.bottom} height:42
        readonly property real sideWidth:Math.max(0,Math.min(170,(width-68)/2))
        readonly property real modeWidth:Math.max(1,Math.min(54,(sideWidth-8)/3))
        Row{anchors.left:parent.left;height:parent.height;spacing:4
            SoulButton{id:gear;objectName:"cameraWebcamSettings";width:Math.min(36,controls.sideWidth*.4);height:parent.height;informationEnabled:false;selected:cameraOwner.cameraSettingsOpen;Accessible.name:"Camera Settings";onLeftClicked:if(cameraOwner.cameraSettingsOpen)cameraOwner.closeCameraSettings();else pane.openSettings()}
            SoulCanvasCombo{
                id:timerCombo;objectName:"cameraWebcamTimer";property bool menuKeyboardInputOwned:true;width:Math.max(1,Math.min(62,controls.sideWidth-gear.width-4));height:parent.height;implicitWidth:width;implicitHeight:height
                model:[{label:"OFF",seconds:0},{label:"3 S",seconds:3},{label:"5 S",seconds:5},{label:"10 S",seconds:10}];textRole:"label"
                currentIndex:[0,3,5,10].indexOf(cameraOwner.webcamCountdown)
                enabled:!pane.intent&&!cameraOwner.recording
                onActivated:index=>cameraOwner.webcamCountdown=model[index].seconds
            }
        }
        CancelButton{cancelActive:!pane.webcamRecording&&!!pane.intent;keyboardActivationSignal:"leftClicked";
            id:shutter;objectName:"cameraWebcamShutter";anchors.horizontalCenter:parent.horizontalCenter;height:parent.height;width:Math.max(1,Math.min(180,parent.width-2*controls.sideWidth-8))
            label:pane.webcamRecording?"STOP + SAVE":pane.intent?"CANCEL":cameraOwner.webcamMode==="photo"?"TAKE PICTURE":cameraOwner.webcamMode==="video"?"RECORD":"SCAN QR"
            accentColor:cancelActive||pane.webcamRecording?Colors.red:Colors.cyan
            labelPixelSize:Math.min(11,Math.max(7,(width-7)/Math.max(1,label.length)*1.65))
            available:pane.webcamRecording&&!cameraOwner.busy||!!pane.intent||pane.actionable&&(cameraOwner.webcamMode!=="qr"||pane.qrReady)&&!(pane.helperMode==="qr"&&pane.helperRunning)
            onLeftClicked:pane.trigger()
        }
        Row{anchors.right:parent.right;height:parent.height;spacing:4
            Repeater{model:[{id:"photo",label:"PHOTO"},{id:"video",label:"VIDEO"},{id:"qr",label:"QR"}]
                ModeButton{required property var modelData;objectName:"cameraWebcamMode_"+modelData.id;width:controls.modeWidth;height:controls.height;textOnly:true;bordered:true;labelText:modelData.label;labelFontSize:Math.min(9,Math.max(6,width/5))
                    selected:cameraOwner.webcamMode===modelData.id
                    interactive:!pane.webcamRecording&&!cameraOwner.busy
                    onTriggered:pane.chooseMode(modelData.id)
                }
            }
        }
    }
}
