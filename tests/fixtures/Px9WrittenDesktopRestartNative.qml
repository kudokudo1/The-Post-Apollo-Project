import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:test
    TestEvent {id:pointer}
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]; panelWidth:520; panelLeftMargin:200
        splitHifiPlayers:false; anchors.top:true; anchors.left:true; shelfMediaPortOwner:shelf
        sideMixerOpen:true; opticalOpen:true
    }
    CredenzaW {id:shelf;menuOpen:true;sizeTick:33;screen:Quickshell.screens[0];shelfMediaDeck:deck}
    readonly property bool saving: Quickshell.env("PA_PX9_DURABLE_STAGE")==="save"
    property int phase:0
    onPhaseChanged:console.info("PX9_DURABLE_PHASE",saving,phase)
    property int ticks:0
    property var cached:null
    property var blank:null
    property var written:null
    property var savedRow:null
    property int savedCue:-1
    property bool hoverSent:false
    function find(p,name,seen=[]) {
        if(!p||seen.includes(p))return null;if(p.objectName===name)return p;seen.push(p);
        if(p.contentItem){const hit=find(p.contentItem,name,seen);if(hit)return hit;}
        for(const list of [p.children,p.data,p.resources]){try{for(let i=0;i<(list?.length??0);++i){const r=find(list[i],name,seen);if(r)return r;}}catch(_){}}
        return null;
    }
    function check(ok,why){if(!ok)throw Error(why);}
    function click(key,button=Qt.LeftButton){check(pointer.mouseClick(key,key.width/2,key.height/2,button,Qt.NoModifier,0),"actual pointer key");}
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
            if(++test.ticks>400)throw Error("timeout "+test.phase+" "+shelf.topMediaFeedback+" "+deck.opticalWriteNotice);
            if(!test.cached){
                const face=test.find(deck.contentItem,"mediaDeckOpticalSidecarHousing"),owner=test.find(deck,"mediaDeckLooseDiscOwner");
                const desktop=test.find(deck,"mediaDeckDesktopMediaOwner"),layout=test.find(shelf.contentItem,"shelfExplorerLayout");
                const cue=test.find(face,"mediaDeckOpticalCueKey1"),dot=test.find(cue,"mediaDeckOpticalCueSavedDot");
                const play=test.find(face,"mediaDeckOpticalFaceKey_toggle");
                if(!face?.opticalControlsReady||!owner||!desktop||!layout||!cue||!dot||!play||!deck.screen)return;
                test.cached={face,owner,desktop,layout,cue,dot,play};
            }
            const {face,owner,desktop,layout,cue,dot,play}=test.cached;
            if(!face.opticalControlsReady||!desktop.startupDone)return;
            if(test.saving) switch(test.phase) {
            case 0: {
                const d=deck.opticalSpindleSeat.fullDiameter;
                test.blank=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,
                    caption:"DATA CD-R",diameter:d,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")});
                test.check(owner.parkOpticalEject(test.blank,deck.opticalDiscPileMouth(),d),"exact issued blank");
                test.phase++;return;
            }
            case 1: {
                const s=owner.windows.find(w=>w.disc===test.blank);
                if(!s?.pilePickable)return;test.drop(s);test.phase++;return;
            }
            case 2:
                if(deck.opticalBlankDisc!==test.blank||layout.scanning)return;
                if(layout.currentPath!==layout.homePath+"/Music"){layout.go(layout.homePath+"/Music",0);return;}
                const row=layout.rows.find(r=>r.name==="Silent.wav");if(!row)return;
                test.check(layout.selectRow(row),"exact Shelf row");test.phase++;return;
            case 3: {
                const key=test.find(layout,"shelfWriteCdr");
                if(!key?.visible||!key.available)return;test.click(key);test.phase++;return;
            }
            case 4:
                if(!deck.opticalWrittenDisc)return;
                test.written=deck.opticalWrittenDisc;
                test.check(!play.available&&deck.beginOpticalEject(),"filled exact receipt, no autoplay, eject");
                test.phase++;return;
            case 5: {
                const s=owner.windows.find(w=>w.disc===test.written);
                if(!s?.pilePickable)return;test.drop(s);test.phase++;return;
            }
            case 6:
                if(deck.opticalMountedReceipt!==test.written||!play.available)return;
                test.check(play.action==="play"&&!face.cueSaved(0),"stopped at first reseat");
                test.click(play);test.phase++;return;
            case 7:
                if(play.action!=="pause"||!face.cueCanSet()||face.cueObservation.positionMs<200)return;
                test.click(play);test.phase++;return;
            case 8:
                if(play.action!=="play"||!face.cueCanSet())return;
                test.click(cue,Qt.MiddleButton);test.phase++;return;
            case 9:
                test.check(face.cueSaved(0)&&dot.visible,"real recorded cue");
                test.savedCue=face.cueSlots[0];
                test.check(deck.beginOpticalEject(),"eject for explicit Save");test.phase++;return;
            case 10: {
                const s=owner.windows.find(w=>w.disc===test.written);
                if(!s?.desktopSaveEnabled||!s.desktopSaveIdle)return;
                const key=test.find(s.contentItem,"mediaDeckDesktopDiscSave");
                if(!key)return;
                if(!key.visible){
                    const r=s.parkedRect;
                    pointer.mouseMove(s.contentItem,r.x+r.width*.7,r.y+r.height*.65,20,Qt.NoButton,Qt.NoModifier);
                    return;
                }
                test.click(key);test.phase++;return;
            }
            case 11: {
                const row=desktop.readyRows.find(r=>r.receipt?.kind==="optical-written");
                if(!row||desktop.pending||owner.liveLoose.some(d=>d===test.written))return;
                test.check(row.receipt.written.blank.instance===test.written.writtenReceipt.blank.instance
                    && row.receipt.written.sha256===test.written.writtenReceipt.sha256
                    && row.receipt.identity===test.written.identity&&row.receipt.cues[0]===test.savedCue,
                    "durable readback verifies exact unchanged receipt and actual cue");
                console.info("PX9_WRITTEN_DESKTOP_SAVE_NATIVE_PASS",test.savedCue);
                step.running=false;Qt.exit(0);return;
            }
            } else switch(test.phase) {
            case 0: {
                const row=desktop.readyRows.find(r=>r.receipt?.kind==="optical-written");if(!row)return;
                test.savedRow=row;test.savedCue=row.receipt.cues[0];
                test.check(test.savedCue>=0&&!deck.opticalMountedReceipt&&!play.available&&!face.cueSaved(0)
                    && !deck.opticalCueMemory.length,"restart restores placement, not seat or transport");
                const scene=desktop.sceneForOutput(deck.screen);
                const token=scene?.renderedToken(row);
                if(!token?.visible||!token.width){if(test.ticks%20===0)console.info("PX9_DURABLE_WAIT_SCENE",!!scene,!!token,scene?.readyItems?.length,desktop.readyRows.length);return;}
                const x=token.width*.7,y=token.height*.5;
                test.check(scene.sameRecord(token.modelData.row,row),"exact rendered QVariant receipt");
                test.check(pointer.mousePress(token,x,y,Qt.LeftButton,Qt.NoModifier,0),"actual saved-disc pointer press");
                test.check(scene.capture?.item?.row?.id===row.id,"actual saved-disc scene capture");
                pointer.mouseMove(token,x+100,y-50,20,Qt.LeftButton,Qt.NoModifier);
                test.check(scene.capture?.dragging===true,"actual saved-disc scene drag");
                pointer.mouseRelease(token,x+100,y-50,Qt.LeftButton,Qt.NoModifier,0);
                test.check(!!desktop.drop,"actual release dispatches exact resume");
                test.phase++;return;
            }
            case 1: {
                const s=owner.windows.find(w=>w.disc?.kind==="px9-data-cdr-written");
                if(!s||desktop.drop||!s.pilePickable)return;
                test.written=s.disc;
                test.check(!desktop.readyRows.some(r=>r.id===test.savedRow.id)
                    && test.written.writtenReceipt.blank.instance===test.savedRow.receipt.written.blank.instance
                    && test.written.writtenReceipt.sha256===test.savedRow.receipt.written.sha256
                    && deck.writtenCueSlots(test.written)[0]===test.savedCue&&!deck.opticalMountedReceipt,
                    "exact saved record resumed with cue, still loose and silent");
                test.drop(s);test.phase++;return;
            }
            case 2:
                if(deck.opticalMountedReceipt!==test.written||!play.available)return;
                test.check(play.action==="play"&&face.cueSaved(0)&&dot.visible&&face.cueSlots[0]===test.savedCue
                    && !face.cueCanJump(0),"new owner stopped cue recalled without autoplay");
                test.click(play);test.phase++;return;
            case 3:
                if(play.action!=="pause"||!face.cueCanSet())return;test.click(play);test.phase++;return;
            case 4:
                if(play.action!=="play"||!face.cueCanJump(0))return;test.click(cue);test.phase++;return;
            case 5:
                if(!face.cueObservation||Math.abs(face.cueObservation.positionMs-test.savedCue)>300)return;
                test.check(play.action==="play","recalled exact persistent cue remains paused");
                console.info("PX9_WRITTEN_DESKTOP_RESTART_NATIVE_PASS",test.savedCue);
                step.running=false;Qt.exit(0);return;
            }
        }catch(e){console.error("PX9_WRITTEN_DESKTOP_NATIVE_FAIL",test.saving,test.phase,String(e),e.stack);step.running=false;Qt.exit(1);}
    }
}
