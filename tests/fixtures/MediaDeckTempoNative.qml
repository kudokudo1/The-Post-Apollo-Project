import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property int priorBeat:0
    property real priorTap:0
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_HIFI_TEMPO_WIDTH"))
        splitHifiPlayers:false; anchors.top:true; anchors.left:true
        sideMixerOpen:true
    }
    QtObject {
        id:fakeMaster
        property bool masterAvailable:true
        property real masterVolume:.50
        property string masterTicket:"owned:tempo-fixture"
        property int calls:0
        function requestMasterVolume(v,t){if(t!==masterTicket||v<0||v>1)return false;masterVolume=v;calls++;return true;}
    }
    function find(i,n) {
        if(!i)return null;
        if(i.objectName===n)return i;
        for(const c of i.children??[]) {const f=find(c,n);if(f)return f;}
        return null;
    }
    function require(ok,msg) {if(!ok)throw Error(msg);}
    function click(item){pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20);}
    function rotate(ring){
        const r=ring.width/2;
        pointer.mousePress(ring,r,2,Qt.LeftButton,Qt.NoModifier,20);
        pointer.mouseMove(ring,ring.width-2,r,20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(ring,ring.width-2,r,Qt.LeftButton,Qt.NoModifier,20);
    }
    Timer {
        interval:170; repeat:true; running:true
        onTriggered: try {
            if(++witness.ticks>200)throw Error("fixture timeout "+witness.phase);
            const bank=deck.px6ChannelSurface;
            if(!bank?.monitoring||!deck.mixerControlsReady)return;
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const select=witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const fx1=witness.find(deck.contentItem,"mediaDeckPx6FxKeyI");
            const fx2=witness.find(deck.contentItem,"mediaDeckPx6FxKeyII");
            const tempo=witness.find(menu,"mediaDeckTempoReadout");
            const clock=witness.find(menu,"mediaDeckTempoClockReadout");
            const owner=deck.tempoOwner;
            if(!menu||!ring||!select||!shift||!fx1||!fx2||!tempo||!clock||!owner)return;
            if(witness.phase===0) {
                require(menu.page==="home"&&!owner.running&&owner.bpm===120,"default owner stopped");
                menu.masterOwner=fakeMaster;
                rotate(ring);
            } else if(witness.phase===1) {
                require(menu.masterReadoutActive&&fakeMaster.calls>0&&fakeMaster.masterVolume>.5&&owner.bpm===120,"home ring still exact master, tempo untouched");
                click(select);
            } else if(witness.phase===2) {
                require(menu.tempoPage&&tempo.visible&&!menu.masterReadoutActive,"real home center opens Tempo");
                rotate(ring);
            } else if(witness.phase===3) {
                require(owner.bpm>120&&fakeMaster.calls===1,"Tempo ring adjusts BPM not master");
                menu.ringTurn(22000);require(owner.bpm===400,"tempo max");
                menu.ringTurn(-22000);require(owner.bpm===40,"tempo min");
                menu.ringTurn(80*22-menu.rotationCarry);require(owner.bpm===120,"tempo restored from exact detent; got "+owner.bpm);
                click(select);
            } else if(witness.phase===4) {
                require(owner.running,"real center starts local clock");
                const state=owner.snapshot();
                if(state.beat<2)return;
                witness.priorBeat=state.beat;
                click(fx2);
            } else if(witness.phase===5) {
                require(owner.running&&owner.snapshot().beat<witness.priorBeat,"real FX II resets beat anchor");
                require(!menu.fxTwoDraftEnabled,"FX II not effect in tempo");
                click(fx1);
            } else if(witness.phase===6) {
                const stamp=owner.clockState.lastTapMs;
                require(stamp>=0,"first physical tap");
                if(owner.nowMs()-stamp<430)return;
                witness.priorTap=stamp;
                click(fx1);
            } else if(witness.phase===7) {
                const interval=owner.clockState.lastTapMs-witness.priorTap;
                require(interval>=150&&interval<=1500&&owner.bpm===Math.round(60000/interval),"actual tap interval BPM "+interval);
                require(!menu.fxDraftEnabled,"FX I not effect in tempo");
                click(shift);
            } else if(witness.phase===8) {
                require(menu.page==="home"&&owner.running&&!deck.mixerShiftLatched,"physical Shift exits without stopping owner");
                click(shift);
            } else if(witness.phase===9) {
                require(deck.mixerPhysicalShiftArmed,"physical system Shift");
                click(select);
            } else if(witness.phase===10) {
                require(menu.page==="system"&&owner.running,"system opened independently");
                menu.ringTurn(44);
                click(select);
            } else if(witness.phase===11) {
                require(menu.tempoPage&&menu.tempoFromSystem&&owner.running,"System Tempo same owner");
                click(select);
            } else if(witness.phase===12) {
                require(!owner.running&&owner.snapshot().beat===0,"center stops local clock");
                menu.back();
                require(menu.page==="system","System Tempo back");
                menu.ringTurn(22);
                click(select);
            } else if(witness.phase===13) {
                require(menu.clockPage&&clock.visible&&clock.source==="INT"&&clock.choice==="INT","actual internal clock");
                menu.ringTurn(22);
                click(select);
            } else if(witness.phase===14) {
                require(clock.choice==="USB"&&!clock.choiceAvailable&&owner.clockSource==="INT"&&!owner.midiOutAvailable,"USB preview cannot claim external sync");
                menu.ringTurn(22);
                click(select);
            } else if(witness.phase===15) {
                require(clock.choice==="BLE"&&!clock.choiceAvailable&&owner.clockSource==="INT"&&!owner.midiOutActive,"BLE and MIDI output unavailable");
                click(shift);
            } else if(witness.phase===16) {
                require(menu.page==="home"&&!deck.mixerShiftLatched,"Shift exits Clock");
                console.info("HIFI_TEMPO_NATIVE_PASS",deck.panelWidth,menu.width,menu.height,owner.bpm);
                Qt.exit(0);return;
            }
            witness.phase++;
        }catch(e){console.error("HIFI_TEMPO_NATIVE_FAIL "+e);Qt.exit(1);}
    }
}
