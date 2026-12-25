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
    property int ticks:0;property int phase:0;property string exact:"";property real firstPosition:0;property double startTime:0;property bool checking:false
    function find(p,name){if(!p)return null;if(p.objectName===name)return p;for(const c of p.children??[]){const r=find(c,name);if(r)return r;}return null;}
    function require(ok,why){if(!ok)throw Error(why);}
    Timer {interval:140;repeat:true;running:true
        onTriggered:try {
            if(witness.checking)return;witness.checking=true;
            witness.require(++witness.ticks<160,"timeout "+witness.phase);
            const face=witness.find(deck.contentItem,"mediaDeckOpticalSidecarHousing"), video=witness.find(deck.contentItem,"mediaDeckTinyVideo");
            if(!face?.opticalControlsReady||!video)return;
            const rate=witness.find(face,"mediaDeckOpticalCueDial0"),level=witness.find(face,"mediaDeckOpticalCueDial1"),secondary=witness.find(face,"mediaDeckOpticalSecondaryDisplay"),line=witness.find(face,"mediaDeckOpticalLineLevelDisplay");
            if(!rate||!level||!secondary||!line)return;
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
                witness.require(video.run("stop"),"stop exact local DVD");witness.phase++;return;
            case 4:
                witness.require(!rate.enabled&&!secondary.powered&&video.playbackRate===1&&!video.setVarispeed(witness.exact,2),"stale rate invalidated and one-x reset");
                console.warn("PX9_DVD_DIAL_NATIVE_PASS");Qt.quit();return;
            }
        }catch(e){console.error("PX9_DVD_DIAL_NATIVE_FAIL",witness.phase,String(e));Qt.exit(1)}finally{witness.checking=false}
    }
}
