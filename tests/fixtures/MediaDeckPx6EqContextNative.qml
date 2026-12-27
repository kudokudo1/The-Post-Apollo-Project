import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property int elapsed:0
    property var snapshot:null
    property int captureState:0
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_EQ_WIDTH"))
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
    function within(item,host) {
        const p=item.mapToItem(host,0,0),q=item.mapToItem(host,item.width,item.height);
        return p.x>=-.1&&p.y>=-.1&&q.x<=host.width+.1&&q.y<=host.height+.1;
    }
    Timer {
        interval:170; repeat:true; running:true
        onTriggered: try {
            if(++witness.ticks>100)throw Error("fixture timeout phase "+witness.phase);
            const bank=deck.px6ChannelSurface;
            if(!bank?.monitoring||!deck.mixerControlsReady)return;
            const dial=witness.find(bank,"mediaDeckPx6Eq_recorder_high");
            const radio=witness.find(bank,"mediaDeckPx6Eq_radio_low");
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const eq=witness.find(bank.readout,"mediaDeckPx6EqReadout");
            const mic=witness.find(bank.readout,"mediaDeckPx6MicrophoneStatus");
            if(!dial||!radio||!eq||!menu||!mic)return;
            if(witness.phase<9&&(!dial.inputAvailable||!radio.inputAvailable))return;
            const track=witness.find(eq,"mediaDeckPx6EqTrack");
            const value=witness.find(eq,"mediaDeckPx6EqValue");
            const graph=witness.find(eq,"mediaDeckPx6EqPresetGraph");
            const rotary=witness.find(eq,"mediaDeckPx6EqRotaryIndex");
            if(witness.phase===0) {
                require(!eq.visible&&menu.page==="home","default screen unchanged");
                witness.snapshot={micVisible:mic.visible};
                deck.mixerEqPresets={"recorder/high":0,"recorder/mid":-7,"recorder/low":3,"radio/low":-4};
                pointer.mousePress(dial,dial.width/2,2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===1) {
                require(eq.visible&&bank.eqReadoutActive&&track.text==="I"&&value.text==="0 dB"
                    &&graph.settings.join(",")==="3,-7,0"&&!mic.visible,
                    "real knob press selects exact dry track without altering preset");
                require(within(track,eq)&&within(value,eq)&&within(graph,eq)
                    &&graph.height>=7,"compact readout geometry "+eq.width+"x"+eq.height);
                pointer.mouseMove(dial,dial.width-2,dial.height/2,20,Qt.LeftButton,Qt.NoModifier);
            } else if(witness.phase===2) {
                const actual=deck.mixerEqPresets["recorder/high"];
                require(actual>0&&actual<=18&&bank.eqSelection.value===actual&&value.text==="+"+actual+" dB"
                    &&Math.abs(rotary.rotation-witness.find(dial,"mediaDeckPx6BandDialIndexInk").rotation)<.001
                    &&graph.settings[2]===actual,"real rotary move -> exact owner + graph + physical angle");
                pointer.mouseRelease(dial,dial.width-2,dial.height/2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseClick(radio,radio.width/2,radio.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===3) {
                require(eq.visible&&track.text==="III"&&value.text==="-4 dB"
                    &&bank.eqSelection.channel==="radio","different real channel and band");
            } else if(witness.phase===4) {
                if(witness.captureState===0) {
                    witness.captureState=1;
                    eq.grabToImage(image=>{
                        if(!image.saveToFile(Quickshell.env("PA_PX6_EQ_CAPTURE")+"/eq-"+deck.panelWidth+".png"))
                            witness.captureState=-1;
                        else witness.captureState=2;
                    });
                    return;
                }
                require(witness.captureState!==-1,"synthetic capture failed");
                if(witness.captureState===1)return;
                menu.openSystem();
            } else if(witness.phase===5) {
                require(menu.visible&&menu.page==="system"&&!eq.visible&&bank.inspectedEqKey==="",
                    "system menu takes priority and clears previous EQ page");
                menu.reset();
            } else if(witness.phase===6) {
                require(!eq.visible&&mic.visible===witness.snapshot.micVisible&&menu.page==="home","original readout restored");
                pointer.mouseClick(radio,radio.width/2,radio.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===7) {
                if(witness.elapsed===0)require(eq.visible,"dry screen reopened");
                if(eq.visible) {
                    if(++witness.elapsed>22)throw Error("EQ page failed to retire");
                    return;
                }
            } else if(witness.phase===8) {
                require(!eq.visible&&bank.inspectedEqKey==="","original home after idle");
                pointer.mouseClick(radio,radio.width/2,radio.height/2,Qt.LeftButton,Qt.NoModifier,20);
                deck.mixerFxBypassed=true;
            } else if(witness.phase===9) {
                require(eq.visible&&dial.inputAvailable&&bank.inspectedEqKey==="radio/low","FX bank bypass leaves independent track EQ available");
                require(deck.mixerEqPresets["radio/low"]===-4,"inspection never overwrites values");
                radio.request(-2);require(deck.mixerEqPresets["radio/low"]===-2,"EQ remains editable while FX bank bypassed");
                console.info("PX6_EQ_CONTEXT_NATIVE_PASS",deck.panelWidth,eq.width,eq.height);
                Qt.exit(0);return;
            }
            witness.phase++;
        } catch(e) { console.error("PX6_EQ_CONTEXT_NATIVE_FAIL "+e);Qt.exit(1); }
    }
}
