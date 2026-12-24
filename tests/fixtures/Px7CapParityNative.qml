import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:Number(Quickshell.env("PA_CAP_WIDTH") || "360")
        panelLeftMargin:550
        splitHifiPlayers:false; rightSidePanelOpen:true
        anchors.top:true; anchors.left:true
    }
    function find(parent,name) {
        if (!parent) return null;
        if (parent.objectName===name) return parent;
        for (const child of parent.children??[]) {
            const got=find(child,name);
            if (got) return got;
        }
        return null;
    }
    function check(ok,detail) { if (!ok) throw Error(detail); }
    function clickCenter(grip,button) {
        pointer.mouseClick(grip,grip.width/2,grip.height/2,button,Qt.NoModifier,0);
    }
    function sameCap(closed,raised) {
        check(closed && raised && closed.apertureRadius===raised.apertureRadius
            && Math.abs(closed.projectedOuterRadius-raised.projectedOuterRadius)<.01
            && Math.abs(closed.capFaceDepth-raised.capFaceDepth)<.001
            && Math.abs(closed.fixedCapPhase-raised.fixedCapPhase)<.001
            && Qt.colorEqual(closed.capInk,raised.capInk),"shared cap changed projected face geometry/phase/material");
    }
    property int phase: 0
    property int ticks: 0
    property int settledTicks: 0
    property bool grabbed: false
    property bool grabFailed: false
    property var firstCap: null
    function snapshot(item,name) {
        grabbed=false; grabFailed=false;
        item.grabToImage(result=>{
            grabFailed=!result.saveToFile(Quickshell.env("HOME")+"/"+name+".png");
            grabbed=true;
        });
    }
    Timer {
        id: timer
        repeat:true; running:true; interval:180
        onTriggered: try {
            if (++witness.ticks>90) throw Error("timeout phase "+witness.phase);
            const panel=witness.find(deck.contentItem,"mediaDeckRightSidePanel");
            const reel=witness.find(deck.contentItem,"mediaDeckRecorderJogWheel");
            const legacy=witness.find(deck.contentItem,"mediaDeckRecorderHubFeedback");
            const closed=witness.find(deck.contentItem,"mediaDeckPx7ClosedCapPaint");
            const raised=witness.find(deck.contentItem,"mediaDeckPx7RaisedCapPaint");
            const reverse=witness.find(deck.contentItem,"mediaDeckPx7TapeCarrierCap");
            const menu=deck.px7TopMenu;
            if (!panel?.item || !reel || !legacy || !deck.recorderControlsReady) return;
            if (witness.phase===0) {
                if (!reel.enabled) return;
                witness.check(legacy.visible,"plate hub must remain visible outside orb");
                witness.clickCenter(reel,Qt.LeftButton);
                witness.phase=1; return;
            }
            if (witness.phase===9 && !deck.recorderTakeBrowserOpen) {
                if (!reel.enabled) return;
                witness.check(legacy.visible && reel.enabled,"plate did not retain original hub");
                console.warn("PX7_CAP_PARITY_NATIVE_PASS",deck.panelWidth);
                timer.running=false;Qt.exit(0);return;
            }
            if (!menu || !closed || !raised || !reverse || !menu.glassSettled
                    || menu.tapeReelBusy() || menu.orbInMotion) return;
            switch(witness.phase) {
            case 1:
                witness.check(closed.visible && !raised.visible && !legacy.visible && !reverse.visible,"closed cap not exclusive");
                witness.check(Math.abs(menu.topLidCap.width-closed.projectedOuterRadius*2)<.05,"closed hit misses physical cap");
                witness.sameCap(closed,raised);
                if(++witness.settledTicks<4)return;
                witness.settledTicks=0;
                // Heat/press color is part of the shared painter. Compare
                // a neutral frame taken after pointer leaves this control.
                pointer.mouseMove(menu.topLidCap,-20,-20,0,Qt.NoButton,Qt.NoModifier);
                witness.snapshot(closed,"disc-closed");
                witness.phase=2;return;
            case 2:
                if (!witness.grabbed) return;
                witness.check(!witness.grabFailed,"closed cap raster unavailable");
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=3;return;
            case 3:
                if(!menu.lidRaised)return;
                witness.sameCap(closed,raised);
                witness.check(!closed.visible && raised.visible && !legacy.visible && !reverse.visible,"raised disc has legacy overlay");
                witness.check(menu.topLidCap.objectName==="mediaDeckRecorderMirrorLatch"
                    && menu.topLidCap.enabled,"raised actual cap not reachable");
                witness.check(!witness.find(deck.contentItem,"mediaDeckRecorderBackToReel").enabled,"old hit owner still active");
                if(++witness.settledTicks<4)return;
                witness.settledTicks=0;
                pointer.mouseMove(menu.topLidCap,-20,-20,0,Qt.NoButton,Qt.NoModifier);
                witness.snapshot(raised,"disc-raised");
                witness.phase=4;return;
            case 4:
                if(!witness.grabbed)return;
                witness.check(!witness.grabFailed,"raised cap raster unavailable");
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=5;return;
            case 5:
                if(menu.lidRaised)return;
                witness.check(closed.visible&&!legacy.visible,"real raised latch failed to close");
                menu.rollCarrier();
                witness.phase=6;return;
            case 6:
                if(!deck.px7TapeRackView || menu.orbInMotion)return;
                witness.check(closed.visible&&!reverse.visible&&!legacy.visible,"tape side legacy cap leakage");
                witness.sameCap(closed,raised);
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=7;return;
            case 7:
                if(!menu.lidRaised)return;
                witness.check(menu.tapeHatchReady && raised.visible && !closed.visible
                    && !reverse.visible && !legacy.visible,"tape hatch duplicate cap/owner");
                witness.sameCap(closed,raised);
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=8;return;
            case 8:
                if(menu.lidRaised)return;
                witness.check(deck.px7TapeRackView && closed.visible && !legacy.visible,"tape latch lost view");
                witness.clickCenter(menu.topLidCap,Qt.LeftButton);
                witness.phase=9;return;
            case 9:
                // Browser item disappears after mechanical close, so
                // this final check is handled above before skipping it.
                break;
            }
        } catch(e) {
            console.error("PX7_CAP_PARITY_NATIVE_FAIL",e);
            timer.running=false;Qt.exit(1);
        }
    }
}
