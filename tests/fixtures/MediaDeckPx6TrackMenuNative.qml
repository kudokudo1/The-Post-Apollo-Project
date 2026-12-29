import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent {id:pointer}
    property int editedLow:4
    property bool stepping:false
    property int phase:0
    property int ticks:0
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_TRACK_WIDTH"))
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
    function click(item) {pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20);}
    function turn(ring, degrees) {
        const r=ring.width/2-2, c=ring.width/2;
        const a=degrees*Math.PI/180;
        pointer.mousePress(ring,Math.round(c),Math.round(c-r),Qt.LeftButton,Qt.NoModifier,20);
        pointer.mouseMove(ring,Math.round(c+r*Math.sin(a)),Math.round(c-r*Math.cos(a)),20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(ring,Math.round(c+r*Math.sin(a)),Math.round(c-r*Math.cos(a)),Qt.LeftButton,Qt.NoModifier,20);
    }
    Timer {
        interval:170; repeat:true; running:true
        onTriggered: {
            if(witness.stepping)return;
            witness.stepping=true;
            try {
            if(++witness.ticks>100)throw Error("fixture timeout "+witness.phase);
            const bank=deck.px6ChannelSurface;
            if(!bank?.monitoring||!deck.mixerControlsReady)return;
            const rec=witness.find(bank,"mediaDeckPx6Mute_recorder");
            const radio=witness.find(bank,"mediaDeckPx6Mute_radio");
            const dial=witness.find(bank,"mediaDeckPx6Eq_recorder_low");
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const select=witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            if(!rec||!radio||!menu||!shift||!select||!dial||!ring)return;
            const current=witness.find(menu,"mediaDeckPx6TrackReadout");
            const eq=witness.find(menu,"mediaDeckPx6EqReadout");
            if(witness.phase===0) {
                require(menu.page==="home"&&rec.symbol==="four-point-star","default home");
                deck.mixerEqPresets={"recorder/high":3,"recorder/mid":-2,"recorder/low":4};
                click(shift);
            } else if(witness.phase===1) {
                require(deck.mixerShiftLatched&&rec.navigating&&rec.interactive,"shift enables exact navigable key");
                click(rec);
            } else if(witness.phase===2) {
                require(menu.trackPage&&menu.trackChannel==="recorder"&&menu.trackMode==="filter"
                    &&current.selection.track==="I"&&current.selection.pretty==="OFF","shifted first exact track filter "+JSON.stringify([menu.page,menu.trackChannel,menu.trackMode,current.selection,deck.mixerShiftLatched,rec.navigating,rec.activationContext]));
                turn(ring,30);
                require(menu.trackPresets.recorder.filter===1,"filter draft only");
                click(rec);
            } else if(witness.phase===3) {
                require(menu.trackMode==="eq"&&eq.selection.band==="high"&&eq.selection.value===3,"actual EQ readback");
                turn(ring,50);
                require(deck.mixerEqPresets["recorder/high"]===3,"selector does not change assigned high dial");
                click(select);
            } else if(witness.phase===4) {
                require(menu.trackMode==="eq"&&eq.selection.band==="mid"&&eq.selection.value===-2,"center cycles EQ assigned band");
                click(dial);
            } else if(witness.phase===5) {
                require(eq.selection.band==="low"&&eq.selection.value===4,"actual physical dial chooses low band");
                const cx=dial.width/2,cy=dial.height/2,r=Math.min(cx,cy)-1.5;
                pointer.mousePress(dial,Math.round(cx),Math.round(cy-r),Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(dial,Math.round(cx+r*.7),Math.round(cy-r*.7),20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(dial,Math.round(cx+r*.7),Math.round(cy-r*.7),Qt.LeftButton,Qt.NoModifier,20);
                witness.editedLow=deck.mixerEqPresets["recorder/low"];
                require(witness.editedLow>4&&eq.selection.value===witness.editedLow,"independent physical band edit");
                click(rec);
            } else if(witness.phase===6) {
                require(menu.trackMode==="compressor"&&current.selection.value===0,"compressor preview");
                turn(ring,70);
                require(menu.trackPresets.recorder.compressor===3,"bounded compressor draft");
                click(rec);
            } else if(witness.phase===7) {
                require(menu.trackMode==="gain"&&current.selection.pretty==="0 dB","gain separate from fader");
                turn(ring,50);
                require(menu.trackPresets.recorder.gain===2,"gain draft");
                click(rec);
            } else if(witness.phase===8) {
                require(menu.trackMode==="pan"&&current.selection.value===50,"pan center");
                turn(ring,-30);
                require(menu.trackPresets.recorder.pan===49,"actual bounded draft");
                click(rec);
            } else if(witness.phase===9) {
                require(menu.trackMode==="filter"&&current.selection.value===1,"same track cycle retains draft");
                click(radio);
            } else if(witness.phase===10) {
                require(menu.trackChannel==="radio"&&menu.trackMode==="filter"&&current.selection.track==="III"
                    &&current.selection.value===0&&!menu.trackPresets.radio,"other channel comes with independent settings");
                click(shift);
            } else if(witness.phase===11) {
                require(!deck.mixerShiftLatched&&!rec.navigating&&menu.page==="home","shift exit; normal mute action retained");
                require(deck.mixerEqPresets["recorder/low"]===witness.editedLow&&deck.mixerEqPresets["recorder/high"]===3&&deck.mixerEqPresets["recorder/mid"]===-2,"no unintended EQ write");
                console.info("PX6_TRACK_MENU_NATIVE_PASS",deck.panelWidth,menu.width,menu.height);
                running=false; Qt.callLater(()=>Qt.exit(0));return;
            }
            witness.phase++;
        } catch(e) {console.error("PX6_TRACK_MENU_NATIVE_FAIL "+e);running=false; Qt.callLater(()=>Qt.exit(1));}
            finally {witness.stepping=false;}
        }
    }
}
