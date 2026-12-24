import QtQuick
import Quickshell
import "widgets"
ShellRoot {
 id: test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; sizeTick:Quickshell.env("PA_PX7_OUTPUT_WIDTH")==="360" ? 0 : 67; panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:true; recorderMixerMuted:true; anchors.top:true; anchors.left:true }
 function find(p,n) {if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 function at(i,x,y){return deck.outputSocketPoint(i,x,y)}
 function corners(i){return [[0,0],[i.width,0],[0,i.height],[i.width,i.height]].map(p=>at(i,p[0],p[1]));}
 property bool ready:false
 Timer { running:true; repeat:true; interval:250; onTriggered:{
   const s=test.find(deck.contentItem,"mediaDeckPx7SpeakerDrag");
   if(!s?.enabled||!s.pickerAvailable||!deck.recorderControlsReady)return;
   const p=test.at(s,s.width*.5,s.height*.5);
   if(!test.ready){test.ready=true;console.info("PX7_OUTPUT_READY",JSON.stringify({speaker:p,modelWidth:deck.modelWidth,screen:{width:deck.screen.width,height:deck.screen.height}}));}
   const orb=deck.px7TopMenu, face=orb?.activeOutputMenu;
   const track=test.find(deck.contentItem,"mediaDeckRecorderDomeTrackball");
   const center=track?test.at(track,track.width/2,track.height/2):null;
   const vol=face?test.find(face,"mediaDeckPx7OutputVolume"):null;
   const list=face?test.find(face,"mediaDeckPx7OutputChoices"):null;
   const title=face?test.find(face,"mediaDeckPx7OutputTitle"):null;
   const back=face?test.find(face,"mediaDeckPx7OutputPickerBack"):null;
   const label=face?test.find(face,"mediaDeckPx7OutputVolumeLabel"):null;
   const cap=orb?.topLidCap;
   const x=face&&vol&&list&&title&&back&&label?{
      vol:test.corners(vol),list:test.corners(list),title:test.corners(title),back:test.corners(back),label:test.corners(label),
      center,aperture:face.aperture,capRadius:face.capRadius,scale:face.planeScale,capWidth:cap?.width,
      volPoint:test.at(vol,vol.width*.27,vol.height/2),backPoint:test.at(back,back.width/2,back.height/2),
      current:vol.currentValue,ready:vol.enabledSlider,controlAt:face.controlAt(vol.mapToItem(face,vol.width/2,vol.height/2)),
      capClear:!face.controlAt(Qt.point(face.width/2,face.height/2)),listCount:list.count,
      ownerGain:face.playbackOwner?.mixerGainPercent,ownerMute:face.playbackOwner?.mixerMuted
   }:null;
   console.info("PX7_OUTPUT_STATE",JSON.stringify({face:orb?.orbRestFace,motion:orb?.orbInMotion,device:deck.recorderOutputDeviceId,muted:deck.recorderMixerMuted,gain:deck.recorderMixerGain,x}));
 }}
}
