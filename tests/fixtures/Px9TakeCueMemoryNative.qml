import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:test
    TestEvent {id:pointer}
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]; panelLeftMargin:255; panelWidth:520
        splitHifiPlayers:false; sideMixerOpen:true; opticalOpen:true
    }
    property int ticks:0
    property int phase:0
    onPhaseChanged:console.info("PX9_TAKE_CUE_PHASE",phase)
    property var cached:null
    property var first:null
    property var second:null
    property string originalGesture:""
    property int saved:-1
    property bool movedTop:false
    readonly property var rows:JSON.parse(Quickshell.env("PA_PX9_TAKE_ROWS"))
    function find(p,name,seen=[]) {
        if(!p||seen.includes(p))return null;if(p.objectName===name)return p;seen.push(p);
        for(const list of [p.children,p.data,p.resources]){try{for(let i=0;i<(list?.length??0);++i){const r=find(list[i],name,seen);if(r)return r;}}catch(_){}}
        return null;
    }
    function check(ok,why){if(!ok)throw Error(why);}
    function click(key,button=Qt.LeftButton){check(pointer.mouseClick(key,key.width/2,key.height/2,button,Qt.NoModifier,0),"actual physical key pointer");}
    function createDisc(index) {
        const r=rows[index];
        return Object.freeze({kind:"take",ref:r.ref,identity:r.identity,number:index+1,caption:"Synthetic take",
            artwork:Qt.resolvedUrl("assets/media/wav-apollo-disc.svg"),diameter:deck.opticalSpindleSeat.fullDiameter*2/3});
    }
    function drop(surface) {
        const receipt=surface.disc,pickup=find(deck.contentItem,"mediaDeckOpticalDiscPickup");
        const dest=deck.opticalPointOnOutput(pickup.well.x,pickup.well.y);
        surface.discGrabOffset=Qt.point(surface.parkedRect.width/2,surface.parkedRect.height/2);
        deck.sharedPortableDiscDrop(surface,receipt,dest,false);
        deck.sharedPortableDiscDrop(surface,receipt,dest,true);
    }
    Timer {
        id:step;interval:160;repeat:true;running:true
        onTriggered:try {
            if(++test.ticks>350)throw Error("timeout "+test.phase);
            if(!test.cached){
                const face=test.find(deck.contentItem,"mediaDeckOpticalSidecarHousing"),owner=test.find(deck,"mediaDeckLooseDiscOwner");
                const cue=test.find(face,"mediaDeckOpticalCueKey1"),dot=test.find(cue,"mediaDeckOpticalCueSavedDot");
                const play=test.find(face,"mediaDeckOpticalFaceKey_toggle"),forward=test.find(face,"mediaDeckOpticalFaceKey_forward5");
                if(!face?.opticalControlsReady||!owner||!cue||!dot||!play||!forward)return;
                test.cached={face,owner,cue,dot,play,forward};
            }
            const {face,owner,cue,dot,play,forward}=test.cached;
            if(!face.opticalControlsReady)return;
            switch(test.phase) {
            case 0:
                test.first=test.createDisc(0);test.second=test.createDisc(1);
                test.check(owner.parkOpticalEject(test.first,deck.opticalDiscPileMouth(),test.first.diameter),"real first loose take");
                test.phase++;return;
            case 1:{
                const surface=owner.windows.find(w=>w.disc===test.first);
                if(!surface?.pilePickable)return;
                test.drop(surface);test.phase++;return;
            }
            case 2:
                if(deck.opticalMountedReceipt!==test.first||!play.available)return;
                test.check(!face.cueSaved(0)&&!dot.visible&&play.action==="play","first exact stopped cue");
                test.click(play);test.phase++;return;
            case 3:
                if(play.action!=="pause"||!face.cueCanSet()||face.cueObservation.positionMs<200)return;
                test.click(play);test.phase++;return;
            case 4:
                if(play.action!=="play"||!face.cueCanSet())return;
                test.originalGesture=face.cueGestureTicket;
                test.click(cue,Qt.MiddleButton);test.phase++;return;
            case 5:
                test.check(face.cueSaved(0)&&dot.visible,"exact private take cue stored");
                test.saved=face.cueSlots[0];
                test.click(forward);test.phase++;return;
            case 6:
                if(!face.cueObservation||face.cueObservation.positionMs-test.saved<3500)return;
                test.click(cue);test.phase++;return;
            case 7:
                if(!face.cueObservation||Math.abs(face.cueObservation.positionMs-test.saved)>300)return;
                test.check(play.action==="play"&&deck.beginOpticalEject(),"cue jumped while paused, exact eject");
                test.phase++;return;
            case 8:{
                const surface=owner.windows.find(w=>w.disc===test.first);
                if(deck.opticalMountedReceipt||!surface?.pilePickable)return;
                test.check(!face.cueSaved(0)&&!dot.visible&&!face.jumpCue(0,test.originalGesture),"no active marker after eject");
                test.check(owner.parkOpticalEject(test.second,deck.opticalDiscPileMouth(),test.second.diameter),"actual second loose take");
                test.phase++;return;
            }
            case 9:{
                const surface=owner.windows.find(w=>w.disc===test.second);
                if(!surface?.pilePickable)return;
                test.drop(surface);test.phase++;return;
            }
            case 10:
                if(deck.opticalMountedReceipt!==test.second||!play.available)return;
                test.check(!face.cueSaved(0)&&!dot.visible&&play.action==="play","different file gets no previous marker or autoplay");
                test.check(!face.jumpCue(0,test.originalGesture),"stale original gesture refused");
                test.check(deck.beginOpticalEject(),"eject second stopped take");test.phase++;return;
            case 11:{
                const surface=owner.windows.find(w=>w.disc===test.first);
                if(deck.opticalMountedReceipt||!surface)return;
                if(!surface.pilePickable){
                    if(test.movedTop)return;
                    const top=owner.windows.find(w=>w.disc===test.second&&w.pilePickable);
                    if(!top||!top.looseInputRect.width)return;
                    const r=top.looseInputRect,x=r.x+r.width/2,y=r.y+r.height/2;
                    pointer.mousePress(top.contentItem,x,y,Qt.LeftButton,Qt.NoModifier,0);
                    pointer.mouseMove(top.contentItem,100,1200,20,Qt.LeftButton,Qt.NoModifier);
                    pointer.mouseRelease(top.contentItem,100,1200,Qt.LeftButton,Qt.NoModifier,0);
                    test.movedTop=true;return;
                }
                test.drop(surface);test.phase++;return;
            }
            case 12:
                if(deck.opticalMountedReceipt!==test.first||!play.available)return;
                test.check(face.cueSaved(0)&&dot.visible&&face.cueSlots[0]===test.saved,"same exact WAV recalls stored marker");
                test.check(play.action==="play"&&!face.cueCanJump(0)&&!face.jumpCue(0,test.originalGesture),"stopped and stale gesture refused");
                test.click(play);test.phase++;return;
            case 13:
                if(play.action!=="pause"||!face.cueCanSet())return;
                test.click(play);test.phase++;return;
            case 14:
                if(play.action!=="play"||!face.cueCanJump(0))return;
                test.check(!face.jumpCue(0,test.originalGesture),"stale gesture still invalid");
                test.click(cue);test.phase++;return;
            case 15:
                if(!face.cueObservation||Math.abs(face.cueObservation.positionMs-test.saved)>300)return;
                test.check(play.action==="play","recalled actual private seek stays paused");
                console.info("PX9_TAKE_CUE_MEMORY_NATIVE_PASS",test.saved);step.running=false;Qt.exit(0);return;
            }
        }catch(e){console.error("PX9_TAKE_CUE_MEMORY_NATIVE_FAIL",test.phase,String(e),e.stack);step.running=false;Qt.exit(1);}
    }
}
