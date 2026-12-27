import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property real before:0
    property int called:0
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX6_MASTER_WIDTH"))
        splitHifiPlayers:false; anchors.top:true; anchors.left:true
        sideMixerOpen:true
    }
    QtObject {
        id:fakeMaster
        property bool masterAvailable:true
        property real masterVolume:.50
        property string masterTicket:"owned:fixture:one"
        property int calls:0
        function requestMasterVolume(v,t) {
            if(!masterAvailable||t!==masterTicket||v<0||v>1)return false;
            masterVolume=v;calls++;return true;
        }
    }
    function find(i,n) {
        if(!i)return null;
        if(i.objectName===n)return i;
        for(const c of i.children??[]) {const f=find(c,n);if(f)return f;}
        return null;
    }
    function require(ok,msg) {if(!ok)throw Error(msg);}
    Timer {
        interval:160; repeat:true; running:true
        onTriggered: try {
            if(++witness.ticks>170)throw Error("fixture timeout "+witness.phase+" ready="+deck.mixerControlsReady+" bank="+!!deck.px6ChannelSurface);
            if(!deck.px6ChannelSurface?.monitoring||!deck.mixerControlsReady)return;
            const menu=witness.find(deck.contentItem,"mediaDeckPx6SystemMenu");
            const ring=witness.find(deck.contentItem,"mediaDeckPx6SelectorGrip");
            const select=witness.find(deck.contentItem,"mediaDeckPx6SelectorPush");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const disp=witness.find(menu,"mediaDeckPx6MasterReadout");
            const value=witness.find(disp,"mediaDeckPx6MasterValue");
            if(!menu||!ring||!select||!shift||!disp||!value)return;
            const r=ring.width/2;
            if(witness.phase===0) {
                require(menu.page==="home"&&!disp.visible,"default home");
                // Test-only owner implementing the exact production API.
                menu.masterOwner=fakeMaster;
                pointer.mousePress(ring,r,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,r,20,Qt.LeftButton,Qt.NoModifier);
            } else if(witness.phase===1) {
                require(fakeMaster.calls>0&&fakeMaster.masterVolume>.5&&disp.visible
                    &&value.text===Math.round(fakeMaster.masterVolume*100)+"%","real annular pointer to exact owner/readback");
                witness.before=fakeMaster.masterVolume;
                witness.called=fakeMaster.calls;
                fakeMaster.masterTicket="owned:fixture:replacement";
                pointer.mouseMove(ring,r,ring.height-2,20,Qt.LeftButton,Qt.NoModifier);
            } else if(witness.phase===2) {
                require(fakeMaster.masterVolume===witness.before&&fakeMaster.calls===witness.called,"stale held gesture cannot affect replacement");
                pointer.mouseRelease(ring,r,ring.height-2,Qt.LeftButton,Qt.NoModifier,20);
                require(!menu.masterGestureTicket,"release clears exact ticket");
                fakeMaster.masterAvailable=false;
                pointer.mousePress(ring,r,2,Qt.LeftButton,Qt.NoModifier,20);
                pointer.mouseMove(ring,ring.width-2,r,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(ring,ring.width-2,r,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===3) {
                require(disp.visible&&value.text==="NO MIX"&&fakeMaster.calls===witness.called,"missing owner unavailable; no fallback");
                pointer.mousePress(shift,shift.width/2,shift.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===4) {
                require(shift.pressed,"physical Shift pointer must reach actual pressed key "+JSON.stringify({visible:shift.visible,enabled:shift.enabled,available:shift.available,hovered:shift.hovered,position:shift.mapToItem(deck.contentItem,shift.width/2,shift.height/2),size:[shift.width,shift.height],deckSize:[deck.contentItem.width,deck.contentItem.height]}));
                pointer.mouseRelease(shift,shift.width/2,shift.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===5) {
                require(deck.mixerPhysicalShiftArmed,"physical Shift arms before Selector");
                pointer.mousePress(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===6) {
                pointer.mouseRelease(select,select.width/2,select.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if(witness.phase===7) {
                require(menu.page==="system"&&!disp.visible,"real Shift + Select unchanged");
                menu.reset();
                console.info("PX6_MASTER_UI_NATIVE_PASS",deck.panelWidth,menu.width,menu.height,fakeMaster.calls);
                Qt.exit(0);return;
            }
            witness.phase++;
        }catch(e){console.error("PX6_MASTER_UI_NATIVE_FAIL "+e);Qt.exit(1);}
    }
}
