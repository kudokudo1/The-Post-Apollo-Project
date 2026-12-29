import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    TestCase {id:pause;when:false}
    MediaDeckW {
        id:deck
        menuOpen:true;selectedOutput:Quickshell.screens[0];panelLeftMargin:255;panelWidth:520
        splitHifiPlayers:false;sideMixerOpen:true;opticalOpen:true
    }
    property int ticks:0;property int phase:0;property string exact:"";property real firstPosition:0;property double startTime:0;property bool checking:false;property real savedCue:-1;property string cueReceipt:""
    function find(p,name){if(!p)return null;if(p.objectName===name)return p;for(const c of p.children??[]){const r=find(c,name);if(r)return r;}return null;}
    function require(ok,why){if(!ok)throw Error(why);}
    Timer {interval:140;repeat:true;running:true
        onTriggered:try {
            if(witness.checking)return;witness.checking=true;
            witness.require(++witness.ticks<160,"timeout "+witness.phase);
            const face=witness.find(deck.contentItem,"mediaDeckOpticalSidecarHousing"), video=witness.find(deck.contentItem,"mediaDeckTinyVideo");
            if(!face?.opticalControlsReady||!video)return;
            const rate=witness.find(face,"mediaDeckOpticalCueDial0"),level=witness.find(face,"mediaDeckOpticalCueDial1"),secondary=witness.find(face,"mediaDeckOpticalSecondaryDisplay"),line=witness.find(face,"mediaDeckOpticalLineLevelDisplay");
            const cue=witness.find(face,"mediaDeckOpticalCueKey1"),dot=witness.find(cue,"mediaDeckOpticalCueSavedDot");
            if(!rate||!level||!secondary||!line||!cue||!dot)return;
            switch(witness.phase){
            case 0:
                witness.require(!rate.enabled&&!secondary.powered,"unset rate is cold");
                witness.require(video.seatParkedDvd(JSON.parse(Quickshell.env("PA_PX9_DVD_ROW"))),"exact synthetic local video seat");
                witness.require(video.run("play"),"actual verified MP4 play entry");witness.phase++;return;
            case 1:
                if(!video.playing||!video.varispeedTicket||!rate.enabled||!secondary.powered)return;
                witness.require(!level.enabled&&!line.powered&&!video.hdmiMonitorAttached,"no exact audio output, no line-level claim");
                witness.exact=video.varispeedTicket;
                witness.require(Math.abs(rate.confirmed-.5)<.001&&video.playbackRate===1,"center 1x verified");
                witness.require(!video.setVarispeed("stale",2),"stale owner receipt refused");
                pointer.mousePress(rate,rate.width/2,rate.height/2,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(rate,rate.width/2,rate.height/2-25,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(rate,rate.width/2,rate.height/2-25,Qt.LeftButton,Qt.NoModifier,0);
                witness.phase++;return;
            case 2:
                if(Math.abs(video.playbackRate-1.41)>.02)return;
                witness.firstPosition=video.scrubPosition;witness.startTime=Date.now();witness.phase++;return;
            case 3:
                if(Date.now()-witness.startTime<800)return;
                const elapsed=Date.now()-witness.startTime,advanced=video.scrubPosition-witness.firstPosition;
                witness.require(advanced>elapsed*1.12&&advanced<elapsed*1.85,"actual playback clock reflects faster rate: "+advanced+"/"+elapsed);
                console.info("PX9_DVD_RATE_CLOCK",advanced,elapsed,video.playbackRate,video.pitchTreatment);
                witness.require(video.run("pause"),"pause exact local DVD");witness.phase++;return;
            case 4:
                if(!video.paused||!cue.enabled||!face.cueCanSet())return;
                witness.require(!dot.visible&&!face.cueSaved(0),"unset cue dark");
                witness.cueReceipt=face.cueGestureTicket;
                pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.MiddleButton,Qt.NoModifier,0);
                witness.phase++;return;
            case 5:
                witness.require(face.cueSaved(0)&&dot.visible,"middle click saves exact cue and lights dot");
                witness.savedCue=face.cueSlots[0];
                witness.require(Math.abs(video.scrubPosition-witness.savedCue)<100,"saved actual paused playhead");
                witness.require(!face.jumpCue(0,"stale"),"stale cue owner rejected");
                witness.require(video.seekOwnedDvd(video.scrubTicket,.75),"move away on exact DVD");
                witness.phase++;return;
            case 6:
                if(Math.abs(video.scrubPosition-witness.savedCue)<1000)return;
                pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.LeftButton,Qt.NoModifier,0);
                witness.phase++;return;
            case 7:
                if(Math.abs(video.scrubPosition-witness.savedCue)>250)return;
                witness.require(video.paused,"jump while paused never autoplays");
                witness.require(video.run("stop"),"stop exact local DVD");witness.phase++;return;
            case 8:
                witness.require(!rate.enabled&&!secondary.powered&&video.playbackRate===1&&!video.setVarispeed(witness.exact,2),"stale rate invalidated and one-x reset");
                witness.require(dot.visible&&face.cueSaved(0)&&!face.jumpCue(0,witness.cueReceipt),"same seated cue remains stored, stopped playback cannot jump");
                video.dismiss();witness.phase++;return;
            case 9:
                witness.require(!dot.visible&&!face.cueSaved(0)&&!face.jumpCue(0,witness.cueReceipt),"removed seat cannot reuse old cue");
                console.warn("PX9_DVD_CUE_NATIVE_PASS",witness.savedCue);
                console.warn("PX9_DVD_DIAL_NATIVE_PASS");Qt.quit();return;
            }
        }catch(e){console.error("PX9_DVD_DIAL_NATIVE_FAIL",witness.phase,String(e));Qt.exit(1)}finally{witness.checking=false}
    }
}
