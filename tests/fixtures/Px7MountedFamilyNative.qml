import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack
ShellRoot {
    id: test
    TestCase { id: pointer; when:false }
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:Number(Quickshell.env("PA_PX7_OUTPUT_WIDTH")||"360")
        panelLeftMargin:500; splitHifiPlayers:false; rightSidePanelOpen:true
        recorderTakeBrowserOpen:true; anchors.top:true; anchors.left:true
    }
    property int phase:0
    property int ticks:0
    property var mini:null
    property var ogg:null
    property var owner:null
    property var gestures:null
    property var track:null
    property var mouth:null
    property var globe:null
    property var browsed:null
    function need(ok,why) { if(!ok) throw Error(why); }
    function find(p,n,seen=new Set()) {
        if(!p||seen.has(p))return null; seen.add(p);
        if(p.objectName===n)return p;
        for(const c of Array.from(p.children??[]).concat(Array.from(p.data??[]))) {
            const h=find(c,n,seen);if(h)return h;
        }
        return null;
    }
    function point(menu,cartridge=false) {
        // Scan the production projected hit, not an assumed unprojected diameter.
        for(let dy=0;dy<gestures.height*.4;dy+=2) for(let dx=gestures.width*.4;dx>=0;dx-=2) {
            const p=Qt.point(gestures.width/2+dx,gestures.height/2+dy);
            if(Math.hypot(dx,dy)>menu.orbMenuCapRadius+3 && !!menu.frontMediaHit(p))return p;
        }
        return null;
    }
    function checkTurn(menu,receipt) {
        const actual=test.find(test.globe,"mediaDeckPx7GlobeFrontArtwork");
        console.info("PX7_FRONT_TURN",test.phase,!!actual,test.globe.disc===receipt,actual?.rotation,menu.seatedHandAngle,menu.lensAngle,test.globe.discAngle);
        need(test.globe.disc===receipt && actual && Math.abs(actual.rotation-(menu.seatedHandAngle+menu.lensAngle)*180/Math.PI)<.001
            && Math.abs(actual.rotation)>0,"actual projected front artwork rotation");
        const rear=test.find(test.globe,"mediaDeckPx7GlobeBackingArtwork");
        need(!rear || rear.rotation===0,"backing artwork spun");
    }
    function wheel(menu) {
        const p=point(menu); need(!!p,"no exposed projected wheel point");
        pointer.mouseWheel(track,p.x,p.y,0,120);
    }
    function eject(menu) {
        const p=point(menu);need(!!p,"no exposed projected eject point");
        pointer.mouseClick(gestures,p.x,p.y,Qt.RightButton,Qt.NoModifier,0);
    }
    Timer {
        interval:180;repeat:true;running:true
        onTriggered: try {
            test.need(++test.ticks<125,"timeout phase "+test.phase);
            const menu=deck.px7TopMenu;
            if (!menu?.visible || !menu?.glassSettled || !menu?.orbShowing || menu.orbInMotion) return;
            test.gestures=test.gestures??test.find(deck.contentItem,"mediaDeckRecorderDomeGestures");
            test.track=test.track??test.find(deck.contentItem,"mediaDeckRecorderDomeTrackball");
            test.mouth=test.mouth??test.find(deck.contentItem,"mediaDeckPx7MiniDisc");
            test.owner=test.owner??test.find(deck,"mediaDeckLooseDiscOwner");
            test.globe=test.globe??test.find(deck.contentItem,"mediaDeckPx7MediaGlobe");
            if (!test.globe || !test.gestures?.enabled || !test.track?.enabled || !test.mouth?.ready || !test.owner) return;
            switch(test.phase) {
            case 0: {
                if(menu.slide<1 || menu.orbRestFace!=="disc")return;
                // Synthetic exact physical receipts; no stored user files,
                // no source admission assertion. Actual mounted wheel/eject next.
                test.mini=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,
                    diameter:menu.fullDiameter*2/3,artwork:Qt.resolvedUrl("assets/media/mini-cdr-blank.svg")});
                test.ogg=Stack.makeExample("stock:px7-ogg-example",menu.fullDiameter,menu.exampleArt(Stack.exampleFor("px7-ogg-example")));
                deck.px7SeatedDiscs=Stack.append(Stack.append(Object.freeze([]),test.mini),test.ogg);
                test.phase++;return;
            }
            case 1:
                test.need(deck.px7TopSeat===test.ogg && deck.px7SeatedDiscs.length===2,"fixture exact Ogg top");
                test.wheel(menu);test.phase++;return;
            case 2:
                test.need(deck.mountedHandAngle(test.ogg)!==0 && deck.mountedHandAngle(test.mini)===0
                    && deck.px7TopSeat===test.ogg && !menu.takePort.playing,"wheel changed wrong receipt or transport");
                test.checkTurn(menu,test.ogg);test.eject(menu);test.phase++;return;
            case 3:
                test.need(deck.px7TopSeat===test.mini && deck.px7SeatedDiscs.length===1
                    && test.owner.windows.filter(w=>w.disc===test.ogg).length===1,"top Ogg eject lost or removed lower");
                test.wheel(menu);test.phase++;return;
            case 4:
                test.need(deck.mountedHandAngle(test.mini)!==0 && !menu.takePort.playing,"small exact disc failed wheel");
                test.checkTurn(menu,test.mini);
                test.eject(menu);test.phase++;return;
            case 5:
                test.need(!deck.px7TopSeat && test.owner.windows.filter(w=>w.disc===test.mini).length===1,
                    "last small disc missing or duplicated");
                menu.focusedEntry="stock:data-cdr";test.phase++;return;
            case 6:
                if(menu.frontMedia?.receipt?.kind!=="data-cdr")return;
                test.browsed=menu.frontMedia.receipt;
                test.wheel(menu);test.phase++;return;
            case 7:
                test.need(menu.frontMedia.receipt===test.browsed && deck.mountedHandAngle(test.browsed)!==0
                    && !deck.px7TopSeat && !menu.takePort.playing,"closed browsed stock wheel wrongly rolls or seats");
                test.checkTurn(menu,test.browsed);
                menu.focusedEntry="stock:blank-minidisc";test.phase++;return;
            case 8:
                if(menu.frontMedia?.mode!=="cartridge-stock")return;
                test.eject(menu);test.phase++;return;
            case 9:
                test.need(test.mouth.looseSurfaces[0].token && !deck.px7TopSeat && !menu.takePort.playing,
                    "cartridge exact setout missing or unintended transport");
                console.info("PX7_MOUNTED_FAMILY_NATIVE_PASS",deck.panelWidth);
                Qt.exit(0);return;
            }
        } catch(e) { console.error("PX7_MOUNTED_FAMILY_NATIVE_FAIL",test.phase,String(e));Qt.exit(1);}
    }
}
