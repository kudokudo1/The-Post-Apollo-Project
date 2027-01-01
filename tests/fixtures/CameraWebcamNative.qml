import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int reads:0
    property int shots:0
    property int records:0
    property int stops:0
    property int previews:0
    property int previewStops:0
    property int qrScans:0
    property bool gotAudio:false
    property string jpeg:"/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYyLjI4LjEwMwD/2wBDAAgEBAQEBAUFBQUFBQYGBgYGBgYGBgYGBgYHBwcICAgHBwcGBgcHCAgICAkJCQgICAgJCQoKCgwMCwsODg4RERT/xABNAAEBAAAAAAAAAAAAAAAAAAAABgEBAQEAAAAAAAAAAAAAAAAAAAYHEAEAAAAAAAAAAAAAAAAAAAAAEQEAAAAAAAAAAAAAAAAAAAAA/8AAEQgAeACgAwEiAAIRAAMRAP/aAAwDAQACEQMRAD8AiwEm38AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB/9k="
    property var files:[{name:"One",path:"/tmp/fictional-one.mp4",mediaType:"webcam-video",modifiedMs:1000},{name:"Two",path:"/tmp/fictional-two.mp4",mediaType:"webcam-video",modifiedMs:2000}]
    QtObject{id:backend
        function submit(action,args,done){
            if(action==="status"){h.reads++;done({ok:true,ffmpeg:true,wfRecorder:true,grim:true,slurp:true,swaymsg:true,gio:true,qrDecoder:true,videoDevices:["/dev/video7","/dev/video8"],recording:{recording:false}});return;}
            if(action==="webcamPhoto"&&args[2]==="/dev/video7"){h.shots++;done({ok:true,name:"Fixture.jpg",path:"/tmp/fictional.jpg"});return;}
            if(action==="recordStart"&&args[1]==="webcam"&&args[3]==="/dev/video7"){h.records++;h.gotAudio=args.includes("--audio");done({ok:true,mode:"webcam"});return;}
            if(action==="recordStop"){h.stops++;done({ok:true,name:"Fixture.mp4"});return;}
            if(action==="gallery"){done({ok:true,files:h.files,total:h.files.length,page:0});return;}
            h.check(false,"Unexpected action "+action);done({ok:false});
        }
    }
    QtObject{id:previewFixture
        function start(mode,device,emit,finished){
            if(device!=="/dev/video7"){h.check(false,"wrong device");return;}
            if(mode==="preview"){h.previews++;emit(JSON.stringify({event:"frame",jpeg:h.jpeg}));}
            else if(mode==="qr"){h.qrScans++;emit(JSON.stringify({event:"qr",text:"Fixture QR"}));finished();}
        }
        function stop(){h.previewStops++;}
    }
    CameraW{id:w;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;screen:Quickshell.screens[0];dockCenterX:480;cameraTestTransport:backend;previewTestTransport:previewFixture;menuOpen:true;TestEvent{id:pointer}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(w.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function key(k,mod=Qt.NoModifier){return pointer.keyClick(k,mod,0)}
    function check(ok,msg){if(!ok){console.error("CAMERA_WEBCAM_FAIL",stage,msg);Qt.exit(1);}return ok}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout view="+w.activeView+" busy="+w.busy+" reads="+h.reads);return;}
        const pane=get("cameraWebcamPane");
        if(h.stage===0){const selfie=get("cameraMode_capture"),capture=get("cameraMode_webcam");if(!selfie||!capture||w.busy)return;if(!h.check(selfie.label==="SELFIE"&&capture.label==="CAPTURE"&&selfie.selected&&get("cameraSelfiePage")&&!pane&&h.previews===0&&h.shots===0&&h.click(capture)&&w.activeView==="webcam","stable Selfie and actual webcam nav"))return;h.stage++;return;}
        if(h.stage===1){if(!pane)return;const combo=get("cameraWebcamDevice");if(!combo)return;const shutter=get("cameraWebcamShutter"),mode=get("cameraWebcamMode_qr"),gear=get("cameraWebcamSettings");if(!h.check(!pane.selected&&h.previews===0&&Math.abs(shutter.x+shutter.width/2-pane.width/2)<1&&mode.mapToItem(pane,0,0).x>shutter.x+shutter.width&&gear.mapToItem(pane,0,0).x<shutter.x&&h.click(combo),"centered shutter, side clusters, explicit device selection"))return;h.stage++;return;}
        if(h.stage===2){const combo=get("cameraWebcamDevice");const item=find(combo.popup.contentItem,"cameraWebcamDeviceOption_0")??get("cameraWebcamDeviceOption_0");if(!item)return;if(!h.check(h.click(item),"actual choice"))return;h.stage++;return;}
        if(h.stage===3){if(!h.check(w.webcamDevice==="/dev/video7"&&h.click(get("cameraWebcamPreview"))&&h.previews===1,"explicit preview starts"))return;h.stage++;return;}
        if(h.stage===4){const frame=get("cameraWebcamFrame");if(!frame||frame.status!==Image.Ready)return;if(!h.check(frame.source.toString().startsWith("data:image/jpeg;base64,")&&h.click(get("cameraWebcamSettings")),"real preview pixels and Soul button"))return;h.stage++;return;}
        if(h.stage===5){const pref=get("cameraSettingsPreferences");if(!pref)return;if(!h.check(h.click(pref),"canonical Soul settings menu"))return;h.stage=50;return;}
        if(h.stage===50){const back=get("cameraSettingsBack");if(!back)return;const glyph=find(back,"backDaggerGlyph");if(!h.check(glyph&&glyph.rotation===90&&h.click(back),"actual canonical left dagger returns to Camera settings"))return;h.stage=51;return;}
        if(h.stage===51){const pref=get("cameraSettingsPreferences");if(!pref)return;if(!h.check(h.click(pref),"Back reopened actual settings choice"))return;h.stage=6;return;}
        if(h.stage===6){const guidelines=get("cameraCompositionToggle"),audio=get("cameraRecordAudio"),sound=get("cameraShutterSound");if(!guidelines||!audio||!sound)return;if(!h.check(h.click(guidelines)&&h.click(audio)&&h.click(sound)&&w.webcamGuideLines&&w.webcamRecordAudio&&w.webcamShutterSound&&get("cameraCompositionGuidelines")&&h.click(get("cameraSettingsClose")),"real checkbox effects and no sound fixture"))return;h.stage++;return;}
        if(h.stage===7){pane.forceActiveFocus();if(!h.check(h.key(Qt.Key_Question,Qt.ControlModifier|Qt.ShiftModifier),"actual Ctrl+?"))return;h.stage++;return;}
        if(h.stage===8){if(!get("cameraShortcutGeneral"))return;if(!h.check(w.cameraSettingsOpen&&h.key(Qt.Key_Escape),"keyboard direct Soul shortcuts and Esc"))return;h.stage++;return;}
        if(h.stage===9){if(w.cameraSettingsOpen)return;const timer=get("cameraWebcamTimer");if(!h.check(h.click(timer),"timer popup"))return;h.stage++;return;}
        if(h.stage===10){const timer=get("cameraWebcamTimer");const item=find(timer.popup.contentItem,"cameraWebcamTimerOption_1")??get("cameraWebcamTimerOption_1");if(!item)return;if(!h.check(h.click(item),"3 second timer"))return;h.stage++;return;}
        if(h.stage===11){if(!h.check(w.webcamCountdown===3&&h.click(get("cameraWebcamShutter"))&&pane.remaining===3&&h.shots===0,"explicit countdown not instant shot"))return;h.stage++;return;}
        if(h.stage===12){if(!h.check(h.click(get("cameraWebcamMode_video"))&&pane.remaining===0&&h.shots===0,"mode cancels armed picture"))return;h.stage++;return;}
        if(h.stage===13){pane.forceActiveFocus();const kp=h.key(Qt.Key_P),pm=w.webcamMode,kr=h.key(Qt.Key_R),rm=w.webcamMode,kc=h.key(Qt.Key_C);if(!h.check(kp&&pm==="photo"&&kr&&rm==="video"&&kc&&!w.webcamGuideLines,"actual P/R/C keys "+[kp,pm,kr,rm,kc,w.webcamGuideLines,w.cameraShortcutAvailable,w.webcamShortcutAvailable,w.activeFocusItem?.objectName].join("|")))return;h.stage++;return;}
        if(h.stage===14){const timer=get("cameraWebcamTimer");if(!h.check(h.click(timer),"timer off popup"))return;h.stage++;return;}
        if(h.stage===15){const timer=get("cameraWebcamTimer");const item=find(timer.popup.contentItem,"cameraWebcamTimerOption_0")??get("cameraWebcamTimerOption_0");if(!item)return;if(!h.check(h.click(item),"timer off"))return;h.stage++;return;}
        if(h.stage===16){pane.forceActiveFocus();if(!h.check(w.webcamCountdown===0&&h.key(Qt.Key_T)&&h.records===1&&h.gotAudio&&w.recording&&h.previewStops===1,"T records with explicit audio, preview retired first"))return;h.stage++;return;}
        if(h.stage===17){pane.forceActiveFocus();if(!h.check(h.key(Qt.Key_T)&&h.stops===1&&!w.recording,"T stop"))return;h.stage++;return;}
        if(h.stage===18){if(w.activeView!=="gallery")return;const search=get("cameraGallerySearch");if(!search)return;search.forceActiveFocus();if(!h.check(h.key(Qt.Key_R)&&search.text.toLowerCase()==="r"&&w.webcamMode==="video","focused native text does not trigger camera hotkey"))return;search.clear();search.focus=false;get("cameraMode_gallery").forceActiveFocus();h.stage++;return;}
        if(h.stage===19){if(!h.check(h.key(Qt.Key_Down)&&w.selectedPath===h.files[0].path&&h.key(Qt.Key_Right)&&w.selectedPath===h.files[1].path&&h.key(Qt.Key_G,Qt.ControlModifier),"actual gallery arrow selection and Ctrl+G"))return;h.stage++;return;}
        if(h.stage===20){if(!pane)return;if(!h.check(w.activeView==="webcam"&&h.click(get("cameraWebcamMode_qr"))&&h.click(get("cameraWebcamShutter"))&&h.qrScans===1,"explicit QR scan only"))return;h.stage++;return;}
        if(h.stage===21){const result=get("cameraQrResult");if(!result)return;if(!h.check(result.text==="Fixture QR"&&get("cameraQrCopy")&&h.click(get("cameraWebcamMode_photo"))&&h.click(get("cameraWebcamTimer")),"actual QR text/copy and separate picture timer"))return;h.stage++;return;}
        if(h.stage===22){const timer=get("cameraWebcamTimer");const item=find(timer.popup.contentItem,"cameraWebcamTimerOption_1")??get("cameraWebcamTimerOption_1");if(!item)return;if(!h.check(h.click(item)&&h.click(get("cameraWebcamShutter"))&&pane.remaining===3&&h.shots===0,"real three-second delayed photo"))return;h.stage=23;return;}
        if(h.stage===23){if(h.shots===0)return;if(!h.check(h.shots===1&&h.records===1&&h.stops===1&&h.qrScans===1&&w.activeView==="gallery"&&w.galleryMediaFilter==="webcam","existing Gallery receipt"))return;h.stage++;return;}
        if(h.stage===24){const magick=get("cameraMode_magick"),zoom=get("cameraMode_zoom");if(!magick||!zoom)return;const art=find(magick,"magickArtwork");if(!art||!art.ready)return;if(!h.check(art.participating&&magick.label==="MAGICK"&&magick.x>zoom.x&&h.click(magick)&&w.activeView==="magick","Magick is the fifth actual Camera mode"))return;h.stage++;return;}
        if(h.stage===25){const magick=get("cameraMagickPane");if(!magick)return;magick.forceActiveFocus();if(!h.check(!pane&&h.previews===1&&h.shots===1&&h.records===1&&h.key(Qt.Key_G,Qt.ControlModifier)&&w.activeView==="gallery","Magick does not acquire media; Gallery shortcut remains real"))return;h.stage++;return;}
        if(h.stage===26){get("cameraMode_gallery").forceActiveFocus();if(!h.check(h.key(Qt.Key_G,Qt.ControlModifier)&&w.activeView==="magick","Gallery returns to Magick"))return;h.stage++;return;}
        if(h.stage===27){const magick=get("cameraMagickPane");if(!magick)return;magick.forceActiveFocus();if(!h.check(h.key(Qt.Key_Tab)&&w.activeView==="machine","Mode cycling includes Machine after Magick"))return;h.stage++;return;}
        if(h.stage===28){const machine=get("cameraMachinePane"),magick=get("cameraMode_magick"),button=get("cameraMode_machine");if(!machine||!button)return;machine.forceActiveFocus();if(!h.check(button.label==="MACHINE"&&button.x>magick.x&&h.key(Qt.Key_Tab)&&w.activeView==="capture"&&h.key(Qt.Key_Backtab,Qt.ShiftModifier)&&w.activeView==="machine","Machine is sixth actual mode and keyboard wraps"))return;console.info("CAMERA_WEBCAM_PASS");Qt.quit();}
    }}
}
