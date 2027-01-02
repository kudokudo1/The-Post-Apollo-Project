import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id:test
 MediaDeckW { id: deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:360; panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:true; sideMixerOpen:true; anchors.top:true; anchors.left:true }
 TestEvent{id:pointer}
 QtObject{id:replay;property int pauses:0;function prepareSocketPatch(){++pauses;return true;}}
 property var routeOwner:null
 property var target:null
 property var loose:null
 property string name:""
 property var start:null
 property int steps:0
 property int phase:0
 property int cycle:0
 function check(v,msg){if(!v){console.error("HIFI_EXTRACTION_FAIL",phase,cycle,msg,target?.unplugAvailable,target?.visibleExtractionSeat?.id,target?.ejecting);Qt.callLater(()=>Qt.exit(1))}return v}
 function find(p,n){if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const h=find(c,n);if(h)return h;}return null;}
 function right(i,y){pointer.mouseClick(i,i.width*.5,y,Qt.RightButton,Qt.NoModifier,0)}
 Timer{interval:120;repeat:true;running:true;onTriggered:{
   if(++test.steps>260){test.check(false,"timeout");return;}
   if(test.phase===0) {
     let n=["mediaDeckPx7SpeakerDrag","mediaDeckPx6SpeakerDrag","mediaDeckHiFiSpeakerDrag"][test.cycle];
     test.target=test.find(deck.contentItem,n);
     if(!test.target?.unplugAvailable)return;
     test.name=test.target.housing.objectName;
     if(test.cycle===0){
        test.right(test.target,test.target.height*.65);
        if(!test.check(!test.target.ejecting&&!deck.unpluggedJacks[test.name]&&(deck.recorderOrbOutputRequested||deck.recorderOutputPickerOpen),"grille still opens output picker"))return;
        deck.toggleRecorderOutputPicker();
     }
     test.start=test.target.visualHomeTip;
     pointer.mousePress(test.target,test.target.width*.5,test.target.height*.65,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(test.target,test.target.width*.5+4,test.target.height*.65+6,20,Qt.LeftButton,Qt.NoModifier);
     test.phase=2;return;
   }
   if(test.phase===2) {
     const a=test.target.extraction,tip=test.target.lifecycle.tip;
     if(!test.check(!!a&&!a.cleared&&Math.abs(tip.x-a.origin.x)<.7,"partial pull follows real axis"))return;
     pointer.mouseRelease(test.target,test.target.width*.5+4,test.target.height*.65+6,Qt.LeftButton,Qt.NoModifier,0);
     test.phase=3;return;
   }
   if(test.phase===3) {
     if(!test.check(!deck.unpluggedJacks[test.name]&&test.target.unplugAvailable,"partial release returns to original seat"))return;
     if(test.cycle===1){
       test.routeOwner=test.find(deck.contentItem,"mediaDeckReceiverReplayPatch");
       if(!test.check(!!test.routeOwner,"exact mixer route owner"))return;
       test.routeOwner.replay=replay;
       test.routeOwner.recorderRouteKey="fixture-route";
       test.routeOwner.deviceId="fixture-output";
     }
     test.right(test.target,test.cycle===2?test.target.height*.6:3);
     if(test.cycle===1&&!test.check(test.routeOwner.recorderRouteKey===""&&replay.pauses===1,"right click revokes exact synthetic route immediately"))return;
     if(!test.check(test.target.ejecting&&deck.unpluggedJacks[test.name],"throat click releases exact speaker"))return;
     if(test.cycle===2&&!test.check(!!test.target.ejection.turnSign&&test.target.ejectionVisual.angle===0,"edge turn starts axial"))return;
     test.phase=1;return;
   }
   if(test.phase===1) {
     if(test.target.ejecting)return;
     test.loose=test.find(test.find(deck.contentItem,"mediaDeckJackPullPreview").preview.contentItem,"mediaDeckFloatingPlugGrip_"+test.name);
     const pos=deck.plugRestingPosition(test.name);
     const pose=deck.plugParkedPose(test.target);
     if(!test.check(!!pos&&!!pose&&Math.hypot(pose.tip.x-test.start.x,pose.tip.y-test.start.y)>=(test.cycle===2?7.5:9),"loose exact visible position"))return;
     if(!test.check(!!test.loose?.enabled,"actual loose grip available"))return;
     if(test.cycle===2&&!test.check(Math.abs(pose.angle)===90&&pos.x>=0&&pos.y>=0&&pos.x+pose.width<=deck.screen.width&&pos.y+pose.height<=deck.screen.height,"compact main speaker lands fully sideways on its own output"))return;
     const home=test.target.homeSeat, dx=home.x-pose.tip.x,dy=home.y-pose.tip.y;
     pointer.mousePress(test.loose,test.loose.width*.5,test.loose.height*.6,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(test.loose,test.loose.width*.5+dx,test.loose.height*.6+dy,20,Qt.LeftButton,Qt.NoModifier);
     pointer.mouseRelease(test.loose,test.loose.width*.5+dx,test.loose.height*.6+dy,Qt.LeftButton,Qt.NoModifier,0);
     test.phase=4;return;
   }
   if(test.phase===4){
     if(!test.check(!deck.unpluggedJacks[test.name]&&test.target.unplugAvailable,"actual loose speaker returns to stock"))return;
     if(test.cycle===1){
       test.routeOwner.recorderRouteKey="fixture-route-2";
       test.routeOwner.deviceId="fixture-output";
     }
     pointer.mousePress(test.target,test.target.width*.5,test.target.height*.65,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(test.target,test.target.width*.5+(test.cycle===2?38:8),test.target.height*.65+(test.cycle===2?3:38),20,Qt.LeftButton,Qt.NoModifier);
     test.phase=5;return;
   }
   if(test.phase===5){
     if(!test.check(test.target.extraction?.cleared,"full pull clears pin"))return;
     pointer.mouseRelease(test.target,test.target.width*.5+(test.cycle===2?38:8),test.target.height*.65+(test.cycle===2?3:38),Qt.LeftButton,Qt.NoModifier,0);
     test.phase=6;return;
   }
   if(test.phase===6){
     if(!test.check(deck.unpluggedJacks[test.name]&&!!deck.plugParkedPose(test.target),"full pull parks actual speaker"))return;
     if(test.cycle===1&&!test.check(test.routeOwner.recorderRouteKey===""&&replay.pauses===2,"manual pull revokes exact synthetic route"))return;
     console.info("HIFI_EXTRACTION_NATIVE_PASS",test.name);
     if(++test.cycle===3){Qt.quit();return;}
     test.phase=0;return;
   }
 }}
}
