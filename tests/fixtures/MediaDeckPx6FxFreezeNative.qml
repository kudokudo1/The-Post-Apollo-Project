import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property int turns:0
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_FREEZE_WIDTH"))
        splitHifiPlayers:false; anchors.top:true; anchors.left:true
        sideMixerOpen:true
    }
    function find(i,n) {
        if(!i)return null;
        if(i.objectName===n)return i;
        for(const c of i.children??[]) {const f=find(c,n);if(f)return f;}
        return null;
    }
    function require(ok,msg) {if(!ok)throw Error(msg);}
    function click(item){pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20);}
    Timer {
        interval:170; repeat:true; running:true
        onTriggered: try {
            if(++witness.ticks>180)throw Error("fixture timeout "+witness.phase);
            const bank=deck.px6ChannelSurface;
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            if(witness.phase===14){
                if(!menu?.ready || !deck.mixerControlsReady) {
                    require(!menu || (!menu.fxFreezeLatched&&!menu.fxFreezeKeyboardHeld&&!menu.fxTwoDisplayEnabled),"closing clears freeze");
                    console.info("PX6_FX_FREEZE_NATIVE_PASS",deck.panelWidth);
                    Qt.exit(0);return;
                }
                return;
            }
            if(!bank?.monitoring||!deck.mixerControlsReady)return;
            const rec=witness.find(bank,"mediaDeckPx6Mute_recorder");
            const select=witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const fx=witness.find(deck.contentItem,"mediaDeckPx6FxKeyII");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const display=witness.find(menu,"mediaDeckPx6FxTwoReadout");
            if(!rec||!menu||!ring||!select||!fx||!shift||!display)return;
            if(witness.phase===0) {
                require(menu.page==="home"&&!menu.fxFreezeLatched,"default off");
                click(shift);
            } else if(witness.phase===1) {
                require(deck.mixerShiftLatched,"physical shift");
                if(!menu.fxTwoPage){click(fx);return;}
                if(menu.fxTwoMode!=="freeze"){
                    require(++witness.turns<=4,"cycle to freeze exactly after four other modes");
                    click(fx);return;
                }
                require(display.visible&&display.code==="FRZ"&&display.mark==="~"&&display.selection.freeze===0,"freeze screen center dry off");
                click(shift);
            } else if(witness.phase===2) {
                require(!deck.mixerShiftLatched&&menu.fxTwoPage,"unshifted freeze");
                click(fx);
            } else if(witness.phase===3) {
                require(menu.fxFreezeLatched&&menu.fxTwoDisplayEnabled&&display.mark==="~"&&display.dryEnabled&&!menu.fxFreezeKeyboardHeld,"mouse remains latched after release");
                click(rec);
            } else if(witness.phase===4) {
                require(display.targetText==="I"&&menu.fxFreezeLatched,"exact single track while freeze latched");
                const r=ring.width/2;
                pointer.mousePress(ring,r,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,r,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(ring,ring.width-2,r,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===5) {
                require(display.selection.freeze>0,"real selector edits signed freeze parameter");
                menu.ringTurn(-2200);
                require(display.selection.freeze===-50,"negative bound");
                click(select);
            } else if(witness.phase===6) {
                require(display.selection.freeze===0&&menu.fxFreezeLatched&&menu.fxTwoPage,"center resets only freeze parameter");
                click(fx);
            } else if(witness.phase===7) {
                require(!menu.fxFreezeLatched&&display.mark==="~","mouse second click off");
                click(fx);
            } else if(witness.phase===8) {
                require(menu.fxFreezeLatched,"re-latch");
                click(shift);
            } else if(witness.phase===9) {
                require(deck.mixerShiftLatched,"physical shift");
                click(fx);
            } else if(witness.phase===10) {
                require(menu.fxTwoMode==="filter"&&!menu.fxFreezeLatched&&!menu.fxFreezeKeyboardHeld,"switch mode clears freeze only");
                // Real menu controller cycle back; previous physical cycle proven.
                for(let i=0;i<4;i++)menu.openFxTwo(true);
                require(menu.fxTwoMode==="freeze"&&!menu.fxTwoDisplayEnabled,"revisit freeze remains off");
                click(shift);
            } else if(witness.phase===11) {
                require(!deck.mixerShiftLatched,"shift off");
                click(fx);
            } else if(witness.phase===12) {
                require(menu.fxFreezeLatched,"re-latch before bypass");
                deck.mixerFxBypassed=true;
                require(!menu.fxFreezeLatched&&!menu.fxFreezeKeyboardHeld,"bypass clears");
                deck.mixerFxBypassed=false;
                menu.openFxTwo(false);
                require(menu.fxFreezeLatched,"new explicit latch");
            } else if(witness.phase===13) {
                deck.sideMixerOpen=false;
            }
            witness.phase++;
        }catch(e){console.error("PX6_FX_FREEZE_NATIVE_FAIL "+e);Qt.exit(1);}
    }
}
