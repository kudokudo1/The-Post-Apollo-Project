import QtQuick
import Quickshell
import "widgets"
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:true; anchors.top:true; anchors.left:true }
 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 function at(i,x,y){return deck.outputSocketPoint(i,x,y)}
 property bool ready:false
 property bool sawRaised:false
 property string raisedPose:""
 property bool syntheticCapture:false
 Timer { running:true; repeat:true; interval:250; onTriggered:{
   const s=test.find(deck.contentItem,"mediaDeckPx7SpeakerDrag");
   if(!s?.enabled||!s.pickerAvailable||!deck.recorderControlsReady)return;
   const p=test.at(s,s.width*.5,s.height*.5);
   if(!test.ready){test.ready=true;console.info("SPEAKER_ORB_READY",JSON.stringify({speaker:p,screen:{width:deck.screen.width,height:deck.screen.height}}));}
   const orb=deck.px7TopMenu;
   const track=test.find(deck.contentItem,"mediaDeckRecorderDomeTrackball");
   const center=track?test.at(track,track.width/2,track.height/2):null;
   const cap=orb?.topLidCap, capPoint=cap?test.at(cap,cap.width/2,cap.height/2):null;
   const capture=test.find(deck.contentItem,"mediaDeckTakeCapture")??orb?.takePort?.recordPort;
   if(orb?.lidRaised&&orb?.glassSettled){test.sawRaised=true;test.raisedPose=JSON.stringify(deck.px7OrbSession.rotation);}
   // A synthetic owner state exercises only the pointer's established
   // refusal gate. No record operation, worker, stream or device is started.
   if(test.sawRaised&&!test.syntheticCapture&&orb&&!orb.lidRaised&&orb.glassSettled&&!orb.orbInMotion
        && orb.orbRestFace==="disc"&&JSON.stringify(deck.px7OrbSession.rotation)!==test.raisedPose&&capture){
       capture.phase="recording";test.syntheticCapture=true;
   }
   console.info("SPEAKER_ORB_STATE",JSON.stringify({requested:deck.recorderOrbOutputRequested,inputRequested:deck.recorderOrbInputRequested,force:deck.recorderOrbInputForce,picker:deck.recorderOutputPickerOpen,browser:deck.recorderTakeBrowserOpen,face:orb?.orbRestFace,target:orb?.orbTargetFace,pose:orb?.orbRotation,session:deck.px7OrbSession,motion:orb?.orbInMotion,glass:orb?.glassSettled,lid:orb?.lidRaised,close:orb?.closeStackPending,busy:orb?.tapeReelBusy(),ready:orb?.orbOutputReady,enabled:track?.enabled,pressed:track?.pressed,rolling:track?.rolling,center,cap:capPoint,capturePhase:capture?.phase,syntheticCapture:test.syntheticCapture,recordMode:deck.px7DomeRecordMode,radius:track?Math.min(track.width,track.height)/2:0,device:deck.recorderOutputDeviceId,muted:deck.recorderMixerMuted}));
 }}
}
