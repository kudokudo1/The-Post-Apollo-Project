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
    property var receipt:null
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
        onTriggered: try {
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
                test.click(cap,Qt.RightButton);
                test.phase++; return;
            case 2:
                test.need(mouth.blankDataPlayStockState==="out","center cap did not dispatch actual DataPlay stock");
                test.need(!menu.entries.includes("stock:blank-dataplay"),"exact stock duplicated inside globe");
                // Last *seated* ordinary Ogg stock: existing lower-mouth
                // admission creates the exact stack identity with no playback.
                const d=menu.fullDiameter;
                const exact=Stack.makeExample("stock:px7-ogg-example",d,menu.exampleArt(Stack.exampleFor("px7-ogg-example")));
                const screen=deck.screen, slot=mouth.portOnOutput;
                const hand={disc:exact,parkedOutput:screen,parkedRect:Qt.rect(0,0,d,d),discGrabOffset:Qt.point(d/2,d/2),
                    retireExact:r=>{if(hand.disc!==r)return false;hand.disc=null;return true;}};
                test.need(deck.offerPx7LowerDisc(hand,exact,Qt.point(slot.x+slot.width/2,slot.y+d/2),true)
                    && deck.px7SeatedDiscs.length===1 && deck.px7TopSeat===exact,"fixture exact last disc is seated");
                test.receipt=exact;test.phase++;return;
            case 3:
                test.need(key.ejectTarget?.receipt===test.receipt && key.available,"ordinary example missing from physical eject key");
                test.click(key,Qt.LeftButton);test.phase++;return;
            case 4:
                test.need(deck.px7SeatedDiscs.length===0 && deck.px7TopSeat===null,
                    "last receipt remains mounted");
                test.need(owner.windows.filter(w=>w.disc===test.receipt).length===1,"exact ejected receipt duplicated or lost");
                test.need(!deck.executePx7PhysicalEject({mode:"seated",receipt:test.receipt,menu,entry:menu.frontEntry}),
                    "stale pressed ticket must not re-eject");
                console.info("PX7_LAST_DISC_NATIVE_PASS"); Qt.quit();return;
            }
        } catch(e) {console.error("PX7_LAST_DISC_NATIVE_FAIL",e,e.stack); Qt.exit(1);}
    }
}
