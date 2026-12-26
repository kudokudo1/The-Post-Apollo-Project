import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/Px7DiscStack.js" as Stack

ShellRoot {
    id: test
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen:true
        selectedOutput:Quickshell.screens[0]
        panelWidth:360
        panelLeftMargin:500
        splitHifiPlayers:false
        rightSidePanelOpen:true
        recorderTakeBrowserOpen:true
        anchors.top:true; anchors.left:true
    }
    property int phase:0
    property int ticks:0
    onPhaseChanged: console.info("PX7_OPEN_MEDIA_PHASE",phase)
    property var receipt:null
    property bool stepping:false
    function find(p,n,seen=new Set()) {
        if (!p || seen.has(p)) return null;
        seen.add(p);
        if (p.objectName===n) return p;
        for(const c of Array.from(p.children??[]).concat(Array.from(p.data??[]))) {
            const h=find(c,n,seen);if(h)return h;
        }
        return null;
    }
    function need(ok,why) { if(!ok) throw Error(why); }
    function click(item,button) {
        pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0);
    }
    Timer {
        interval:200;repeat:true;running:true
        onTriggered: {
            if (test.stepping) return;
            test.stepping=true;
            try {
            test.need(++test.ticks<130,"timeout phase "+test.phase);
            const menu=deck.px7TopMenu;
            const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel");
            const mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc");
            const owner=test.find(deck,"mediaDeckLooseDiscOwner");
            if (!menu?.glassSettled || !menu?.visible || !panel?.item || !mouth?.ready || !owner) return;
            if (mouth.portOnOutput.x<0) { deck.layoutPositionOutput=deck.screen.name; deck.panelLeftMargin=650; return; }
            const cap=menu.topLidCap;
            const key=test.find(deck.contentItem,"mediaDeckPx7CassetteEject");
            if (!cap?.enabled || !key) return;
            switch(test.phase) {
            case 0: {
                if (!menu.entries.includes("stock:blank-dataplay")) return;
                menu.focusedEntry="stock:blank-dataplay";
                test.phase++;return;
            }
            case 1:
                test.need(menu.frontCartridge==="stock:blank-dataplay" && !menu.visibleTopReceipt
                    && !deck.px7TopSeat && menu.canSetOutCartridge(menu.frontCartridge),"known cartridge has exact out owner, not a round disc receipt");
                test.click(cap,Qt.MiddleButton);
                test.phase=10; return;
            case 10: {
                if (!menu.topHardwareReady || !deck.px7TopReady) return;
                const surface=mouth.glassStockSurface;
                const at=menu.stockCenter(menu.frontCartridge);
                test.need(surface?.effectiveMountedGrip.width>0 && menu.frontMediaHit(at)?.entry==="stock:blank-dataplay",
                    "open dome square DataPlay face not pickable");
                test.need(menu.frontMediaHit(Qt.point(menu.width/2,menu.height*.17))===null,
                    "backing ring steals top cartridge hit");
                const r=surface.effectiveMountedGrip;
                pointer.mouseClick(surface.contentItem,r.x+r.width/2,r.y+r.height/2,Qt.RightButton,Qt.NoModifier,0);
                test.phase=11;return;
            }
            case 11:
                test.need(mouth.blankDataPlayStockState==="out","open face did not dispatch actual DataPlay stock");
                test.need(!menu.entries.includes("stock:blank-dataplay"),"exact stock duplicated inside globe");
                menu.focusedEntry="stock:blank-minidisc";
                test.phase=12;return;
            case 12: {
                if (!menu.topHardwareReady) return;
                const surface=mouth.glassStockSurface;
                const at=menu.stockCenter(menu.frontCartridge);
                test.need(surface?.effectiveMountedGrip.width>0 && menu.frontMediaHit(at)?.entry==="stock:blank-minidisc",
                    "last square MiniDisc not pickable");
                const r=surface.effectiveMountedGrip;
                const down=Qt.point(r.x+r.width/2,r.y+r.height/2);
                const to=Qt.point(down.x+42,down.y+30);
                pointer.mousePress(surface.contentItem,down.x,down.y,Qt.LeftButton,Qt.NoModifier,0);
                console.info("PX7_OPEN_PRESS",surface.heldStock?.media.entry);
                pointer.mouseMove(surface.contentItem,to.x,to.y,20,Qt.LeftButton,Qt.NoModifier);
                console.info("PX7_OPEN_MOVE",surface.attempted,!!surface.lifted,!!mouth.looseSurfaces[0].token);
                pointer.mouseRelease(surface.contentItem,to.x,to.y,Qt.LeftButton,Qt.NoModifier,0);
                console.info("PX7_OPEN_RELEASE",!!mouth.looseSurfaces[0].token,mouth.looseSurfaces[0].transferring);
                test.phase=13;return;
            }
            case 13:
                test.need(!!mouth.looseSurfaces[0].token && !mouth.looseSurfaces[0].transferring
                    && !menu.entries.includes("stock:blank-minidisc"),"last square carrier did not lift and park exactly: token="+!!mouth.looseSurfaces[0].token
                    +" transferring="+mouth.looseSurfaces[0].transferring
                    +" inStock="+menu.entries.includes("stock:blank-minidisc"));
                test.need(!mouth.loaded && !!mouth.looseSurfaces[1].token,
                    "first grab must not auto-seat or replace other carrier");
                console.info("PX7_OPEN_MEDIA_NATIVE_PASS");Qt.quit();return;
            }
        } catch(e) {console.error("PX7_OPEN_MEDIA_NATIVE_FAIL",e,e.stack); Qt.exit(1);} finally {test.stepping=false}
        }
    }
}
