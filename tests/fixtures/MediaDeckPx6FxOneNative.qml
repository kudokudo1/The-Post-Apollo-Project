import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    readonly property bool live: Quickshell.env("PA_TEST_FX1_LIVE") === "1"
    property bool stepping:false
    property int phase:0
    property int ticks:0
    property int muteRequests:0
    property int originalSend:0
    property var observedKey:null
    Connections {
        target:witness.observedKey
        function onToggleRequested(ticket,previousMuted) { witness.muteRequests++; }
    }
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_FX_WIDTH"))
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
    function moveHeld(key,ring,x,y){
        const p=ring.mapToItem(key,x,y);
        pointer.mouseMove(key,Math.round(p.x),Math.round(p.y),20,Qt.LeftButton,Qt.NoModifier);
    }
    function turn(ring,degrees) {
        const r=ring.width/2-2,c=ring.width/2,a=degrees*Math.PI/180;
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
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const fx=witness.find(deck.contentItem,"mediaDeckPx6FxKeyI");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const display=witness.find(menu,"mediaDeckPx6FxOneReadout");
            if(!rec||!radio||!menu||!ring||!fx||!shift||!display||(witness.live&&!deck.px6FxOne.available))return;
            if(witness.phase===0) {
                require(menu.page==="home"&&!menu.fxDraftEnabled,"default off");
                witness.observedKey=rec;
                click(shift);
                click(fx);
            } else if(witness.phase===1) {
                require(menu.fxPage&&display.visible&&display.mark==="~"&&!menu.fxDraftEnabled,"Shift FX opens dry off reverb");
                turn(ring,30);
                if(!witness.live)require(menu.fxPresetIndex===1&&display.preset==="LIGHT","preset selector");
                click(fx);
            } else if(witness.phase===2) {
                if(witness.live && (!deck.px6FxOne.enabled||deck.px6FxOne.preset!=="LARGE"))return;
                require((witness.live?menu.fxEffectEnabled:menu.fxDraftEnabled)&&display.mark==="~"&&rec.fxSending&&!rec.navigating,"zero send remains dry");
                pointer.mousePress(rec,rec.width/2,rec.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===3) {
                require(menu.fxHeldChannel==="recorder"&&display.heldTrack===0&&rec.fxPressCaptured,"real track holding");
                moveHeld(rec,ring,ring.width/2,2);
                moveHeld(rec,ring,ring.width-2,ring.height/2);
            } else if(witness.phase===4) {
                if(witness.live && !deck.px6FxOne.active)return;
                require((witness.live ? deck.px6FxOne.sendLevel("recorder") : menu.fxDraftSends.recorder??0)>0&&display.sends[0]===(witness.live?Math.round(deck.px6FxOne.sendLevel("recorder")*100):menu.fxDraftSends.recorder),
                    "held actual pointer enters+rotates physical ring "+JSON.stringify(menu.fxDraftSends));
                require((witness.live?deck.px6FxOne.preset==="LARGE"&&deck.px6FxOne.sendLevel("radio")===0&&display.mark==="+":menu.fxPresetIndex===1&&!menu.fxDraftSends.radio),"send only, exact channel");
                pointer.mouseMove(rec,rec.width/2,rec.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(rec,rec.width/2,rec.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===5) {
                require(!menu.fxHeldChannel&&!rec.fxPressCaptured&&witness.muteRequests===0,"release never mutes, returns preset");
                witness.originalSend=display.sends[0];
                click(rec);
                require(menu.fxArmedChannel==="recorder"&&!rec.pressed&&rec.compactLatched,"click arms after release");
                turn(ring,30);
            } else if(witness.phase===6) {
                if(witness.live&&display.sends[0]!==witness.originalSend+2)return;
                require(display.sends[0]===witness.originalSend+2&&menu.fxArmedChannel==="recorder","independent physical ring changes armed send");
                click(rec);
                require(!menu.fxHeldChannel&&!rec.compactLatched,"same star disarms");
                click(radio);
                require(menu.fxArmedChannel==="radio"&&radio.compactLatched,"different channel arm");
                turn(ring,30);
            } else if(witness.phase===7) {
                if(witness.live&&display.sends[2]!==2)return;
                require(display.sends[2]===2&&display.sends[0]===witness.originalSend+2,"independent send only");
                click(rec);
                require(menu.fxArmedChannel==="recorder"&&!radio.compactLatched,"switch arm");
                click(rec);
                require(!menu.fxHeldChannel&&witness.muteRequests===0,"disarmed with no mute");
                click(shift);
                require(display.showReturn,"Shift makes return page");
                turn(ring,30);
            } else if(witness.phase===8) {
                if(witness.live&&Math.abs(deck.px6FxOne.returnLevel-.52)>.0001)return;
                require(display.returnPercent===52,"return readback");
                click(shift);
                click(fx);
                witness.phase=8;
            } else if(witness.phase===9) {
                if(witness.live&&deck.px6FxOne.enabled)return;
                require(!menu.fxDraftEnabled&&display.mark==="~","FX off tilde");
                click(rec);
                require(menu.fxArmedChannel==="recorder","arm before bypass");
                deck.mixerFxBypassed=true;
            } else if(witness.phase===10) {
                require(!menu.fxPage&&!menu.fxHeldChannel&&!rec.fxSending&&!fx.available,"bypass retires contextual input");
                require(witness.muteRequests===0,"zero mute actions during FX chord");
                console.info("PX6_FX_ONE_NATIVE_PASS",deck.panelWidth,menu.width,menu.height,witness.live?deck.px6FxOne.sendLevel("recorder"):menu.fxDraftSends.recorder);
                running=false; Qt.callLater(()=>Qt.exit(0));return;
            }
            witness.phase++;
        }catch(e){console.error("PX6_FX_ONE_NATIVE_FAIL "+e);running=false; Qt.callLater(()=>Qt.exit(1));}
            finally {witness.stepping=false;}
        }
    }
}
