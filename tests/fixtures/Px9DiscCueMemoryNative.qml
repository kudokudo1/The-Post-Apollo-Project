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
    onPhaseChanged:console.info("PX9_DISC_CUE_PHASE",phase)
    property var cached:null
    property var first:null
    property var firstDisc:null
    property string firstGesture:""
    property string secondGesture:""
    property int saved:-1
    property bool movedTop:false
    readonly property int firstPosition:3000
    readonly property int secondPosition:8000
    function find(p,name,seen=[]) {
        if(!p||seen.includes(p))return null;
        if(p.objectName===name)return p;
        seen.push(p);
        for(const list of [p.children,p.data,p.resources]){
            try{for(let i=0;i<(list?.length??0);++i){const r=find(list[i],name,seen);if(r)return r;}}catch(_){}
        }
        return null;
    }
    function check(ok,why){if(!ok)throw Error(why);}
    function drop(surface) {
        const receipt=surface.disc,pickup=find(deck.contentItem,"mediaDeckOpticalDiscPickup");
        const dest=deck.opticalPointOnOutput(pickup.well.x,pickup.well.y);
        surface.discGrabOffset=Qt.point(surface.parkedRect.width/2,surface.parkedRect.height/2);
        deck.sharedPortableDiscDrop(surface,receipt,dest,false);
        deck.sharedPortableDiscDrop(surface,receipt,dest,true);
    }
    Timer {
        id:step; interval:160; repeat:true; running:true
        onTriggered:try {
            if(++test.ticks>260)throw Error("timeout phase "+test.phase);
            if(!test.cached){
                const face=test.find(deck.contentItem,"mediaDeckOpticalSidecarHousing");
                const video=test.find(deck.contentItem,"mediaDeckTinyVideo");
                const owner=test.find(deck,"mediaDeckLooseDiscOwner");
                const cue=test.find(face,"mediaDeckOpticalCueKey1");
                const dot=test.find(cue,"mediaDeckOpticalCueSavedDot");
                const play=test.find(face,"mediaDeckOpticalFaceKey_toggle");
                if(!face?.opticalControlsReady||!video||!owner||!cue||!dot||!play)return;
                test.cached={face,video,owner,cue,dot,play};
            }
            const {face,video,owner,cue,dot,play}=test.cached;
            if(!face.opticalControlsReady)return;
            switch(test.phase) {
            case 0:
                test.first=Object.freeze(JSON.parse(Quickshell.env("PA_PX9_DVD_ROW")));
                test.check(video.seatParkedDvd(test.first),"exact synthetic DVD seat");
                test.check(!face.cueSaved(0)&&!dot.visible&&!video.playing,"empty marker, stopped");
                test.check(pointer.mouseClick(play,play.width/2,play.height/2,Qt.LeftButton,Qt.NoModifier,0),"explicit Play pointer");
                test.phase++;return;
            case 1:
                if(!video.playing||!video.scrubTicket)return;
                test.check(video.run("pause"),"pause exact DVD");
                test.phase++;return;
            case 2:
                if(!video.paused||!video.scrubTicket)return;
                test.check(video.seekOwnedDvd(video.scrubTicket,test.firstPosition/video.scrubDuration),"exact paused seek");
                test.phase++;return;
            case 3:
                if(!face.cueCanSet()||Math.abs(video.scrubPosition-test.firstPosition)>250)return;
                test.firstGesture=face.cueGestureTicket;
                test.check(pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.MiddleButton,Qt.NoModifier,0),"actual CUE set pointer");
                test.phase++;return;
            case 4:
                test.check(face.cueSaved(0)&&dot.visible,"first cue lit");
                test.saved=face.cueSlots[0];
                test.check(Math.abs(test.saved-test.firstPosition)<250,"actual recorded position");
                test.check(video.seekOwnedDvd(video.scrubTicket,.85),"move away from first cue");
                test.phase++;return;
            case 5:
                if(Math.abs(video.scrubPosition-test.saved)<1000)return;
                test.check(pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual CUE jump pointer");
                test.phase++;return;
            case 6:
                if(Math.abs(video.scrubPosition-test.saved)>250)return;
                test.check(video.paused&&deck.beginOpticalEject(),"paused jump and exact physical eject");
                test.phase++;return;
            case 7: {
                const surface=owner.windows.find(w=>w.disc?.video===test.first);
                if(!surface?.pilePickable)return;
                test.firstDisc=surface.disc;
                test.check(!face.cueSaved(0)&&!dot.visible&&!face.jumpCue(0,test.firstGesture),"ejected marker cold; old gesture invalid");
                test.check(video.seatParkedDvd(Object.freeze(JSON.parse(Quickshell.env("PA_PX9_DVD_OTHER")))),"distinct exact DVD");
                test.check(!face.cueSaved(0)&&!dot.visible&&face.cueSlots[0]===-1&&!video.playing,"other disc isolated; no autoplay");
                test.check(video.run("play"),"explicit second Play");test.phase++;return;
            }
            case 8:
                if(!video.playing||!video.scrubTicket)return;
                test.check(video.run("pause"),"pause second DVD");test.phase++;return;
            case 9:
                if(!video.paused||!video.scrubTicket)return;
                test.check(video.seekOwnedDvd(video.scrubTicket,test.secondPosition/video.scrubDuration),"seek second DVD");test.phase++;return;
            case 10:
                if(!face.cueCanSet()||Math.abs(video.scrubPosition-test.secondPosition)>250)return;
                test.secondGesture=face.cueGestureTicket;
                test.check(pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.MiddleButton,Qt.NoModifier,0),"set second disc cue");
                test.phase++;return;
            case 11:
                test.check(face.cueSaved(0)&&dot.visible&&Math.abs(face.cueSlots[0]-test.secondPosition)<250,"second owns independent stored cue");
                test.check(!face.jumpCue(0,test.firstGesture),"old first gesture refused on second");
                test.check(deck.beginOpticalEject(),"eject second DVD");test.phase++;return;
            case 12: {
                const surface=owner.windows.find(w=>w.disc===test.firstDisc);
                if(video.selected||!surface)return;
                if(!surface.pilePickable){
                    if(test.movedTop)return;
                    const top=owner.windows.find(w=>w.disc&&w.disc!==test.firstDisc&&w.pilePickable);
                    if(!top||!top.looseInputRect.width)return;
                    const r=top.looseInputRect, x=r.x+r.width/2, y=r.y+r.height/2;
                    // Move the top disc aside through its actual loose grip,
                    // never bypass the pile's pickup rule for the first disc.
                    test.check(pointer.mousePress(top.contentItem,x,y,Qt.LeftButton,Qt.NoModifier,0),"grab top loose DVD");
                    pointer.mouseMove(top.contentItem,100,1200,20,Qt.LeftButton,Qt.NoModifier);
                    pointer.mouseRelease(top.contentItem,100,1200,Qt.LeftButton,Qt.NoModifier,0);
                    test.movedTop=true;return;
                }
                test.drop(surface);test.phase++;return;
            }
            case 13:
                if(!video.selected||video.media!==test.first)return;
                test.check(face.cueSaved(0)&&dot.visible&&face.cueSlots[0]===test.saved,"first exact marker recalled after physical reseat");
                test.check(!video.playing&&!video.paused&&!face.cueCanJump(0),"stopped playback does not seek or autoplay");
                test.check(face.cueGestureTicket!==test.firstGesture&&!face.jumpCue(0,test.firstGesture)&&!face.jumpCue(0,test.secondGesture),"stale same-disc and wrong-disc gestures invalidated");
                test.check(video.run("play"),"explicit reseated Play");test.phase++;return;
            case 14:
                if(!video.playing||!video.scrubTicket)return;
                test.check(video.run("pause"),"pause reseated DVD");test.phase++;return;
            case 15:
                if(!video.paused||!face.cueCanJump(0))return;
                test.check(!face.jumpCue(0,test.firstGesture),"prior gesture denied even after new play");
                test.check(pointer.mouseClick(cue,cue.width/2,cue.height/2,Qt.LeftButton,Qt.NoModifier,0),"recall actual cue pointer");
                test.phase++;return;
            case 16:
                if(Math.abs(video.scrubPosition-test.saved)>250)return;
                test.check(video.paused,"recalled seek stays paused");
                console.warn("PX9_DISC_CUE_MEMORY_NATIVE_PASS",test.saved);step.running=false;Qt.exit(0);return;
            }
        }catch(e){console.error("PX9_DISC_CUE_MEMORY_NATIVE_FAIL",test.phase,String(e),e.stack);step.running=false;Qt.exit(1);}
    }
}
