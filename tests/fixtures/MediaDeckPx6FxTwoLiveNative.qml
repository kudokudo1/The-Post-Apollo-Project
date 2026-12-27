import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:witness
    TestEvent{id:pointer}
    property int phase:0
    property int ticks:0
    property int mutes:0
    property var key:null
    Connections{
        target:witness.key
        function onToggleRequested(ticket,previousMuted){witness.mutes++}
    }
    MediaDeckW {
        id:deck
        menuOpen:true
        selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_FX_WIDTH"))
        splitHifiPlayers:false
        anchors.top:true;anchors.left:true
        sideMixerOpen:true
    }
    function find(i,n){
        if(!i)return null;if(i.objectName===n)return i;
        for(const c of i.children??[]){const f=find(c,n);if(f)return f;}return null;
    }
    function require(ok,msg){if(!ok)throw Error(msg)}
    function click(item){pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20)}
    Timer {
        interval:140;repeat:true;running:true
        onTriggered:try{
            const owner=deck.px6FxOne;
            if(++witness.ticks>220)throw Error("timeout phase "+witness.phase+" owner="+JSON.stringify(owner.insertState))
            if(!owner.insertAvailable||!deck.mixerControlsReady)return;
            const bank=deck.px6ChannelSurface,menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const rec=witness.find(bank,"mediaDeckPx6Mute_recorder");
            const fx=witness.find(deck.contentItem,"mediaDeckPx6FxKeyII");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const display=witness.find(menu,"mediaDeckPx6FxTwoReadout");
            if(!rec||!menu||!fx||!shift||!ring||!display)return;
            const state=owner.insertState;
            switch(witness.phase){
            case 0:
                require(!state.enabled&&!state.active&&menu.page==="home","initial exact dry");
                witness.key=rec;click(shift);break;
            case 1:
                require(deck.mixerShiftLatched,"actual Shift");click(fx);break;
            case 2:
                require(menu.fxTwoPage&&menu.fxTwoMode==="filter"&&display.liveAvailable&&display.mark==="~"&&display.selection.cutoff===50,"filter center no active DSP");
                pointer.mousePress(ring,ring.width/2,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,ring.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(ring,ring.width-2,ring.height/2,Qt.LeftButton,Qt.NoModifier,20);break;
            case 3:
                if(state.settings.cutoff<=50)return;
                require(display.selection.cutoff===state.settings.cutoff&&!state.active,"actual cutoff readback while bypassed");
                click(shift);break;
            case 4:
                require(!deck.mixerShiftLatched,"unshift");click(fx);break;
            case 5:
                if(!state.active)return;
                require(state.target==="main"&&state.mode==="filter"&&display.mark==="+","actual MAIN filter");
                click(rec);break;
            case 6:
                if(state.target!=="rec")return;
                require(state.active&&display.targetText==="I"&&witness.mutes===0,"exact REC insert and no mute");
                click(shift);break;
            case 7:
                click(fx);break;
            case 8:
                if(state.enabled)return;
                require(menu.fxTwoMode==="crusher"&&!display.liveAvailable&&display.mark==="~","unsupported crusher retires previous actual insert");
                require(!owner.request("insert",{target:"rec",mode:"crusher",settings:state.settings,enabled:true}),"unsupported DSP refused");
                click(fx);break;
            case 9:
                if(state.mode!=="distortion")return;
                require(menu.fxTwoMode==="distortion"&&!state.active&&display.liveAvailable,"actual distortion admitted, off");
                click(shift);break;
            case 10:
                click(fx);break;
            case 11:
                if(!state.active)return;
                require(state.mode==="distortion"&&display.mark==="+","actual hard clip");
                menu.ringTurn(44);break;
            case 12:
                if(state.settings.distortion!==2)return;
                require(display.selection.preset==="BLOW","actual bounded drive preset");
                click(shift);break;
            case 13:
                click(fx);break;
            case 14:
                if(state.mode!=="tremolo"||!state.active)return;
                require(display.mark==="+"&&display.liveAvailable&&display.tremoloHz>0,"actual stereo tremolo");
                menu.ringTurn(44);break;
            case 15:
                if(state.settings.tremolo!==52)return;
                click(fx);break;
            case 16:
                if(state.enabled)return;
                require(menu.fxFreezeMode&&!display.liveAvailable&&display.mark==="~","unsupported Freeze retires previous effect");
                click(shift);break;
            case 17:
                click(fx);break;
            case 18:
                require(menu.fxFreezeLatched&&display.dryEnabled&&display.mark==="~"&&display.status==="DRY*"&&!state.active,"Freeze latch explicitly dry");
                click(shift);break;
            case 19:
                click(fx);break;
            case 20:
                if(state.mode!=="filter")return;
                require(!state.active&&menu.fxTwoMode==="filter","back to supported filter");
                click(shift);break;
            case 21:
                click(fx);break;
            case 22:
                if(!state.active)return;
                deck.mixerFxBypassed=true;break;
            case 23:
                if(state.enabled||owner.enabled)return;
                require(!state.active&&!menu.fxTwoPage&&!fx.available&&witness.mutes===0,"FX bypass actual dry and UI retired");
                console.info("PX6_FX_TWO_LIVE_NATIVE_PASS",deck.panelWidth);Qt.exit(0);return;
            }
            witness.phase++;
        }catch(error){console.error("PX6_FX_TWO_LIVE_NATIVE_FAIL",error);Qt.exit(1);}
    }
}
