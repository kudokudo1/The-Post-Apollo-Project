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
        sizeTick: Quickshell.env("PA_WELL_WIDTH") === "360" ? 0 : 67
        panelHeight: Quickshell.env("PA_WELL_WIDTH") === "360" ? 650 : 850
        panelLeftMargin:550
        splitHifiPlayers:false; rightSidePanelOpen:true
        anchors.top:true; anchors.left:true
    }
    function find(p,n) {
        if(!p)return null;if(p.objectName===n)return p;
        for(const c of p.children??[]) {const found=find(c,n);if(found)return found;}
        return null;
    }
    function check(ok,why) { if(!ok)throw Error(why); }
    function clickCenter(grip,button) {
        pointer.mouseClick(grip,grip.width/2,grip.height/2,button,Qt.NoModifier,0);
    }
    property var mini:null
    property var full:null
    property int phase:0
    property int ticks:0
    property int settle:0
    property bool captured:false
    property bool grabFailed:false
    function snapshot(item,name) {
        captured=false;grabFailed=false;
        item.grabToImage(result=>{
            grabFailed=!result.saveToFile(Quickshell.env("HOME")+"/"+name+".png");
            captured=true;
        });
    }
    Timer {
        id: timer
        repeat:true; running:true; interval:180
        onTriggered: try {
            if(++witness.ticks>100)throw Error("timeout phase "+witness.phase);
            const panel=witness.find(deck.contentItem,"mediaDeckRightSidePanel");
            const reel=witness.find(deck.contentItem,"mediaDeckRecorderJogWheel");
            const menu=deck.px7TopMenu;
            if(!panel?.item||!reel||!deck.recorderControlsReady)return;
            if(witness.phase===0){
                if(!reel.enabled)return;
                const diameter=panel.item.recorderDiscWellDiameter;
                witness.mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,
                    diameter:diameter*2/3,artwork:Qt.resolvedUrl("assets/media/mini-cdr-blank.svg")});
                witness.full=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,
                    diameter,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")});
                // Visual witness only: seed disposable stock receipts
                // directly, with their real sizes/art. Separate ownership
                // suites verify actual admission; no user media involved.
                deck.px7SeatedDiscs=Object.freeze([witness.mini]);
                witness.check(deck.px7TopSeat===witness.mini,"one-disc visual fixture failed");
                witness.clickCenter(reel,Qt.LeftButton);
                witness.phase=1;return;
            }
            if(!menu||!menu.glassSettled||menu.tapeReelBusy()||menu.orbInMotion)return;
            const well=witness.find(deck.contentItem,"mediaDeckPx7SharedMediaWell");
            const annulus=witness.find(deck.contentItem,"mediaDeckRecorderTakeAnnulus");
            const rack=witness.find(deck.contentItem,"mediaDeckPx7OpenTapeMagazine");
            if(!well||!annulus||!rack)return;
            switch(witness.phase){
            case 1:
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=2;return;
            case 2:
                if(!menu.topHardwareReady||well.exposure<.99)return;
                witness.check(well.visible&&annulus.visible&&deck.px7SeatedDiscs.length===1,"single-layer actual well not open");
                if(!annulus.isImageLoaded(witness.mini.artwork))return;
                if(++witness.settle<5)return;witness.settle=0;
                witness.snapshot(menu,"well-one-disc");
                witness.phase=3;return;
            case 3:
                if(!witness.captured)return;
                witness.check(!witness.grabFailed,"one-disc raster unavailable");
                deck.px7SeatedDiscs=Object.freeze([witness.full,witness.mini]);
                witness.phase=4;return;
            case 4:
                witness.check(deck.px7SeatedDiscs.length===2&&deck.px7TopSeat===witness.mini
                    && !menu.takePort.playing,"stack changed identity or autoplayed");
                if(!annulus.isImageLoaded(witness.full.artwork))return;
                if(++witness.settle<5)return;witness.settle=0;
                witness.snapshot(menu,"well-two-discs");
                witness.phase=5;return;
            case 5:
                if(!witness.captured)return;
                witness.check(!witness.grabFailed,"stacked raster unavailable");
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=6;return;
            case 6:
                if(menu.lidRaised)return;
                menu.rollCarrier();witness.phase=7;return;
            case 7:
                if(!deck.px7TapeRackView)return;
                witness.clickCenter(menu.topLidCap,Qt.MiddleButton);
                witness.phase=8;return;
            case 8:
                if(!menu.tapeHatchReady||well.exposure<.99)return;
                witness.check(well.visible&&rack.visible&&!annulus.visible,"rear does not expose shared well");
                for(let i=0;i<4;i++)witness.check(!!witness.find(rack,"mediaDeckPx7OpenTapePocket"+i),"actual tape pocket missing");
                if(++witness.settle<5)return;witness.settle=0;
                witness.snapshot(menu,"well-tape");
                witness.phase=9;return;
            case 9:
                if(!witness.captured)return;
                witness.check(!witness.grabFailed,"actual rack raster unavailable");
                witness.check(deck.px7SeatedDiscs.length===2&&deck.px7TopSeat===witness.mini,
                    "opening tape changed disc custody");
                console.warn("PX7_WELL_DEPTH_NATIVE_PASS",deck.panelWidth,well.radius);
                timer.running=false;Qt.exit(0);return;
            }
        }catch(e){console.error("PX7_WELL_DEPTH_NATIVE_FAIL",e);timer.running=false;Qt.exit(1);}
    }
}
