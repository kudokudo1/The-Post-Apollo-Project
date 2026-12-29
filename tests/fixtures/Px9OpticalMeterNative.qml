import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent {id:pointer}
    readonly property bool takeMode: Quickshell.env("PA_PX9_METER_SOURCE")==="take"
    property int phase:0
    onPhaseChanged:console.info("PX9_METER_PHASE",phase)
    property int ticks:0
    property bool stepping:false
    property string firstKey:""
    property var cached:null
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]; panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX9_METER_WIDTH"))
        splitHifiPlayers:false;sideMixerOpen:true;opticalOpen:true;anchors.top:true;anchors.left:true
    }
    function find(p,name,seen=[]) {
        if(!p||seen.includes(p))return null;
        if(p.objectName===name)return p;
        seen.push(p);
        for(const list of [p.children,p.data,p.resources]){
            try{for(let i=0;i<(list?.length??0);++i){const r=find(list[i],name,seen);if(r)return r;}}catch(_){}
        }
        return null;
    }
    function check(ok,msg){if(!ok)throw Error(msg);}
    function click(item){pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20);}
    function seat(transport,name) {
        return transport.seatTrack({source:"local-mpd",kind:"track",id:name},name);
    }
    Timer {
        interval:150;repeat:true;running:true
        onTriggered:{
            if(witness.stepping)return;
            witness.stepping=true;
            try {
                if(++witness.ticks>220)throw Error("timeout phase "+witness.phase);
                if(!witness.cached){
                    const face=find(deck.contentItem,"mediaDeckOpticalSidecarHousing");
                    const meter=find(face,"mediaDeckOpticalStereoMeter"),port=find(face,"mediaDeckOpticalMeterPort");
                    const play=find(face,"mediaDeckOpticalFaceKey_toggle"),stop=find(face,"mediaDeckOpticalFaceKey_stop");
                    const transport=find(deck,"mediaDeckOpticalTransportOwner"),take=find(deck,"mediaDeckOpticalTakeOwner");
                    if(!face?.opticalControlsReady||!meter||!port||!play||!stop||!transport||!take)return;
                    witness.cached={face,meter,port,play,stop,transport,take};
                }
                const {face,meter,port,play,stop,transport,take}=witness.cached;
                if(!face.opticalControlsReady||!meter.visible||!deck.opticalAudioOwner.ready)return;
                if(witness.takeMode){
                    switch(witness.phase){
                    case 0:
                        if(transport.player.snapshot?.opticalTakeReady!==true)return;
                        check(!meter.measured,"take initially cold");
                        const file=JSON.parse(Quickshell.env("PA_PX9_METER_TAKE"));
                        check(take.invoke("seat",Object.freeze({kind:"take",ref:file.uri,identity:file.identity,
                            artwork:Quickshell.shellPath("assets/media/mini-cdr-blank.svg"),
                            diameter:deck.opticalSpindleSeat.fullDiameter*.65,caption:"Fixture"})),"exact take seat");
                        witness.phase++;return;
                    case 1:
                        if(!take.media||!take.ticket||!play.available)return;
                        check(!meter.measured,"seated take cold");
                        click(play);witness.phase++;return;
                    case 2:
                        if(!meter.measured||meter.rightPeak<.2||meter.rightPeak<4*meter.leftPeak)return;
                        console.info("PX9_MOUNTED_TAKE",meter.leftPeak,meter.rightPeak);
                        click(play);witness.phase++;return;
                    case 3:
                        if(take.state!=="pause"||port.activeKey)return;
                        check(!meter.measured&&meter.leftPeak===0&&meter.rightPeak===0,"actual take pause clears");
                        if(!stop.available)return;
                        click(stop);witness.phase++;return;
                    case 4:
                        if(take.state!=="stop"||take.busy)return;
                        if(!take.invoke("eject"))return;
                        witness.phase++;return;
                    case 5:
                        if(take.media||port.activeKey)return;
                        check(!meter.measured,"actual take eject clears");
                        console.info("PX9_OPTICAL_METER_MOUNTED_PASS",deck.panelWidth,"take");
                        running=false;Qt.callLater(()=>Qt.exit(0));return;
                    }
                }
                switch(witness.phase){
                case 0:
                    if(!transport.player.snapshot?.session?.observed || !transport.player.canCueOpticalTrack({source:"local-mpd",kind:"track",id:"left.wav"}))return;
                    check(!meter.measured&&!port.activeKey,"cold before exact seat");
                    check(seat(transport,"left.wav"),"first real optical source seat");
                    witness.phase++;return;
                case 1:
                    if(!transport.seat||!play.available)return;
                    check(!meter.measured&&!port.activeKey,"seated does not read until Play");
                    click(play);witness.phase++;return;
                case 2:
                    if(!meter.measured||meter.leftPeak<.2||meter.leftPeak<4*meter.rightPeak)return;
                    witness.firstKey=port.activeKey;
                    console.info("PX9_MOUNTED_LEFT",meter.leftPeak,meter.rightPeak);
                    click(play);witness.phase++;return;
                case 3:
                    if(transport.player.playbackState!=="pause"||port.activeKey)return;
                    check(!meter.measured&&meter.leftPeak===0&&meter.rightPeak===0,"pause clears meter and child");
                    if(!stop.available)return;
                    click(stop);witness.phase++;return;
                case 4:
                    if(transport.player.playbackState!=="stop"||transport.player.activeRequest)return;
                    check(transport.eject(),"exact eject existing owner");
                    witness.phase++;return;
                case 5:
                    if(transport.seat||transport.player.activeRequest)return;
                    check(!meter.measured&&!port.activeKey,"eject retires meter");
                    if(!seat(transport,"right.wav"))return;
                    witness.phase++;return;
                case 6:
                    if(!transport.seat||!play.available)return;
                    click(play);witness.phase++;return;
                case 7:
                    if(!meter.measured||meter.rightPeak<.2||meter.rightPeak<4*meter.leftPeak)return;
                    check(port.activeKey!==witness.firstKey,"new exact disc gets distinct meter key");
                    console.info("PX9_MOUNTED_RIGHT",meter.leftPeak,meter.rightPeak);
                    // The owner's real original receipt remains in place;
                    // invalidating only the test observation proves stale
                    // values retire without changing or stopping playback.
                    port.observation=null;
                    check(!meter.measured&&meter.leftPeak===0&&meter.rightPeak===0,"stale clears immediately");
                    witness.phase++;return;
                case 8:
                    if(witness.ticks%10===0)console.info("PX9_METER_STALE_WAIT",!!port.activeKey,!!port.desiredKey,port.stopping,port.fresh,stop.available,transport.player.playbackState);
                    if(port.activeKey)return;
                    if(!stop.available)return;
                    click(stop);witness.phase++;return;
                case 9:
                    if(transport.player.playbackState!=="stop"||transport.player.activeRequest)return;
                    port.observation=Qt.binding(()=>transport.player.snapshot);
                    check(transport.eject(),"second exact eject");
                    witness.phase++;return;
                case 10:
                    if(transport.seat||transport.player.activeRequest)return;
                    if(!seat(transport,"silence.wav"))return;
                    witness.phase++;return;
                case 11:
                    if(!transport.seat||!play.available)return;
                    click(play);witness.phase++;return;
                case 12:
                    if(!meter.measured)return;
                    check(meter.leftPeak===0&&meter.rightPeak===0,"measured real silence");
                    if(!stop.available)return;
                    click(stop);witness.phase++;return;
                case 13:
                    if(transport.player.playbackState!=="stop"||port.activeKey)return;
                    check(!meter.measured,"stop retires monitor");
                    console.info("PX9_OPTICAL_METER_MOUNTED_PASS",deck.panelWidth);
                    running=false;Qt.callLater(()=>Qt.exit(0));return;
                }
            }catch(e){console.error("PX9_OPTICAL_METER_MOUNTED_FAIL",witness.phase,e);running=false;Qt.callLater(()=>Qt.exit(1));}
            finally{witness.stepping=false;}
        }
    }
}
