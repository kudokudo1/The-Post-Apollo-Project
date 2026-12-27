import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property int muteRequests:0
    property var observedKey:null
    Connections {
        target:witness.observedKey
        function onToggleRequested(ticket,previousMuted) { witness.muteRequests++; }
    }
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_FX2_WIDTH"))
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
            if(++witness.ticks>170)throw Error("fixture timeout "+witness.phase);
            const bank=deck.px6ChannelSurface;
            if(!bank?.monitoring||!deck.mixerControlsReady)return;
            const rec=witness.find(bank,"mediaDeckPx6Mute_recorder");
            const radio=witness.find(bank,"mediaDeckPx6Mute_radio");
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const select=witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const fx=witness.find(deck.contentItem,"mediaDeckPx6FxKeyII");
            const fxOne=witness.find(deck.contentItem,"mediaDeckPx6FxKeyI");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const display=witness.find(menu,"mediaDeckPx6FxTwoReadout");
            if(!rec||!radio||!menu||!ring||!select||!fx||!fxOne||!shift||!display)return;
            if(witness.phase===0) {
                require(menu.page==="home"&&!menu.fxTwoDraftEnabled,"default off");
                witness.observedKey=rec;
                click(shift);
            } else if(witness.phase===1) {
                require(deck.mixerShiftLatched,"actual shift armed");
                click(fx);
            } else if(witness.phase===2) {
                require(menu.fxTwoPage&&display.visible&&display.mark==="~"&&display.targetText==="MAIN"
                    &&menu.fxTwoMode==="filter"&&display.selection.cutoff===50,"Shift FX II opens filter MAIN dry off");
                const r=ring.width/2;
                pointer.mousePress(ring,r,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,r,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(ring,ring.width-2,r,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===3) {
                require(display.selection.cutoff>50&&display.selection.resonance===0,"real annulus edits cutoff");
                click(select);
            } else if(witness.phase===4) {
                require(menu.fxTwoFilterParameter==="resonance"&&menu.fxTwoPage,"center selects resonance, not System");
                menu.ringTurn(66);
                require(display.selection.resonance===3,"resonance edits distinct");
            } else if(witness.phase===5) {
                require(rec.fxSelecting && rec.interactive && rec.enabled,"FX II channel target available before pointer");
                click(rec);
            } else if(witness.phase===6) {
                require(display.targetText==="I"&&menu.fxTwoTarget==="recorder"&&witness.muteRequests===0,"real exact channel selection no mute; target="+menu.fxTwoTarget+" display="+display.targetText+" mute="+witness.muteRequests+" bounds="+rec.width+"x"+rec.height);
                click(rec);
            } else if(witness.phase===7) {
                require(display.targetText==="MAIN"&&!menu.fxTwoTarget&&witness.muteRequests===0,"same track again MAIN");
                click(radio);
            } else if(witness.phase===8) {
                require(display.targetText==="III","other Roman channel exact");
                click(fx);
            } else if(witness.phase===9) {
                require(menu.fxTwoMode==="crusher"&&display.selection.preset==="SHAPE","shift again crusher");
                for(const [steps,expected] of [[1,"BEND"],[1,"CHIP"],[1,"BIT"]]) {
                    menu.ringTurn(steps*22);require(display.selection.preset===expected,"crusher preset "+expected);
                }
                click(fx);
            } else if(witness.phase===10) {
                require(menu.fxTwoMode==="distortion"&&display.selection.preset==="PUSH","shift again distortion");
                for(const expected of ["DRIVE","BLOW","DESTROY"]) {
                    menu.ringTurn(22);require(display.selection.preset===expected,"distortion preset "+expected);
                }
                click(fx);
            } else if(witness.phase===11) {
                require(menu.fxTwoMode==="tremolo"&&display.selection.tremolo===50,"shift again tremolo");
                menu.ringTurn(2200);require(display.selection.tremolo===99,"tremolo bounded 99");
                menu.ringTurn(-4400);require(display.selection.tremolo===0,"tremolo bounded 0");
                click(shift);
            } else if(witness.phase===12) {
                require(!deck.mixerShiftLatched&&menu.fxTwoPage,"leave Shift latch without changing target");
                click(fx);
            } else if(witness.phase===13) {
                require(menu.fxTwoDraftEnabled&&display.mark==="~"&&display.dryEnabled&&display.targetText==="III"&&menu.fxTwoMode==="tremolo","regular FX II toggle only dry draft");
                click(fx);
            } else if(witness.phase===14) {
                require(!menu.fxTwoDraftEnabled&&display.mark==="~","FX II off");
                click(fxOne);
            } else if(witness.phase===15) {
                require(menu.fxPage&&!menu.fxTwoPage&&menu.fxDraftEnabled,"FX I remains independent");
                require(witness.muteRequests===0,"no accidental mute");
                deck.mixerFxBypassed=true;
            } else if(witness.phase===16) {
                require(!menu.fxPage&&!menu.fxTwoPage&&!fx.available&&!fxOne.available,"physical bypass retires effect UI");
                console.info("PX6_FX_TWO_NATIVE_PASS",deck.panelWidth,menu.width,menu.height);
                Qt.exit(0);return;
            }
            witness.phase++;
        }catch(e){console.error("PX6_FX_TWO_NATIVE_FAIL "+e);Qt.exit(1);}
    }
}
