import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot{
    id:witness
    TestEvent{id:pointer}
    property int phase:0
    property int ticks:0
    property int muteRequests:0
    property var observedKey:null
    property int changedHigh:0
    Connections {
        target:witness.observedKey
        function onToggleRequested(ticket,previousMuted){witness.muteRequests++}
    }
    MediaDeckW{
        id:deck
        menuOpen:true;selectedOutput:Quickshell.screens[0];panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_FX_WIDTH"))
        splitHifiPlayers:false;anchors.top:true;anchors.left:true;sideMixerOpen:true
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const f=find(c,n);if(f)return f;}return null}
    function click(i){pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,20)}
    function require(ok,msg){if(!ok)throw Error(msg)}
    Timer{
        interval:150;repeat:true;running:true
        onTriggered:try{
            const owner=deck.px6FxOne;
            if(++witness.ticks>210)throw Error("timeout "+witness.phase+" tracks="+JSON.stringify(owner.trackState))
            if(!owner.tracksAvailable||!deck.mixerControlsReady)return;
            const bank=deck.px6ChannelSurface,menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const rec=witness.find(bank,"mediaDeckPx6Mute_recorder"),radio=witness.find(bank,"mediaDeckPx6Mute_radio");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const dial=witness.find(bank,"mediaDeckPx6Eq_recorder_high");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const current=witness.find(menu,"mediaDeckPx6TrackReadout"),eq=witness.find(menu,"mediaDeckPx6EqReadout");
            if(!rec||!radio||!shift||!dial||!ring||!menu)return;
            const state=owner.trackReadback("recorder");
            switch(witness.phase){
            case 0:
                require(state.gain===0&&state.pan===50&&state.filter===0&&state.high===0,"neutral actual track");
                deck.mixerEqPresets={"recorder/high":13};require(dial.gain===0&&dial.live,"old draft not promoted");
                witness.observedKey=rec;click(shift);break;
            case 1:
                require(deck.mixerShiftLatched,"physical shift");click(rec);break;
            case 2:
                if(!current)return;
                require(menu.trackPage&&menu.trackChannel==="recorder"&&menu.trackMode==="filter"&&current.live&&current.selection.value===0,"actual filter screen");
                pointer.mousePress(ring,ring.width/2,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,ring.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(ring,ring.width-2,ring.height/2,Qt.LeftButton,Qt.NoModifier,20);break;
            case 3:
                if(state.filter===0)return;
                require(current.selection.value===state.filter&&current.live,"physical selector confirmed signed filter");click(rec);break;
            case 4:
                if(!eq)return;
                require(menu.trackMode==="eq"&&eq.live&&eq.selection.value===0,"actual EQ page");
                pointer.mousePress(dial,dial.width/2,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(dial,dial.width-2,dial.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(dial,dial.width-2,dial.height/2,Qt.LeftButton,Qt.NoModifier,20);break;
            case 5:
                if(state.high<=0)return;
                require(eq.selection.value===state.high&&dial.gain===state.high&&eq.live&&state.mid===0&&state.low===0,"confirmed exact physical high dial");
                witness.changedHigh=state.high;deck.mixerFxBypassed=true;break;
            case 6:
                require(dial.inputAvailable&&menu.trackPage&&eq.live&&state.high===witness.changedHigh,"FX bank bypass does not bypass EQ");
                dial.request(witness.changedHigh-1);break;
            case 7:
                if(state.high!==witness.changedHigh-1)return;
                require(dial.gain===state.high&&eq.selection.value===state.high,"EQ actual edit during FX bypass");
                witness.changedHigh=state.high;click(rec);break;
            case 8:
                if(!current)return;
                require(menu.trackMode==="compressor"&&!current.live,"compressor explicitly dry");
                menu.ringTurn(66);require(menu.trackPresets.recorder.compressor===3&&state.high===witness.changedHigh,"compressor preview never writes actual DSP");
                click(rec);break;
            case 9:
                if(!current)return;
                require(menu.trackMode==="gain"&&current.live&&current.selection.value===0,"actual trim page");
                menu.ringTurn(22);menu.ringTurn(22);break;
            case 10:
                if(state.gain!==2)return;
                require(current.selection.value===2&&state.high===witness.changedHigh,"trim independent of EQ");
                click(rec);break;
            case 11:
                if(!current)return;
                require(menu.trackMode==="pan"&&current.live&&current.selection.value===50,"actual stereo balance center");
                menu.ringTurn(-220);break;
            case 12:
                if(state.pan!==40)return;
                require(current.selection.value===40&&state.gain===2&&state.high===witness.changedHigh,"balance actual independent trim EQ");
                click(radio);break;
            case 13:
                if(!current)return;
                require(menu.trackChannel==="radio"&&menu.trackMode==="filter"&&current.live&&current.selection.value===0&&owner.trackReadback("radio").gain===0,"separate exact radio track");
                click(shift);break;
            case 14:
                require(menu.page==="home"&&!rec.navigating&&witness.muteRequests===0,"exit restores ordinary mute, no accidental action");
                click(dial);break;
            case 15:{
                const home=witness.find(bank.readout,"mediaDeckPx6EqReadout");
                require(home?.visible&&home.live&&home.selection.value===state.high&&deck.mixerEqPresets["recorder/high"]===13,"actual home EQ readout, dry preset untouched");
                console.info("PX6_TRACK_LIVE_NATIVE_PASS",deck.panelWidth);Qt.exit(0);return;
            }}
            witness.phase++;
        }catch(e){console.error("PX6_TRACK_LIVE_NATIVE_FAIL",e);Qt.exit(1)}
    }
}
