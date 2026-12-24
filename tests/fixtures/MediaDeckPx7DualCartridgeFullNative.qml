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
    property bool stepping:false
    property int ticks:0
    property var receipt:null
    property var second:null
    function dragInto(surface,mouth) {
        const article=find(surface.contentItem,"mediaDeckLooseCassetteArticle");
        need(!!article,"actual loose mounted article");
        const slot=mouth.portOnOutput;
        const target=Qt.point(slot.x+slot.width/2,slot.y-surface.token.height*.3);
        const item=surface.contentItem;
        const start=article.mapToItem(item,article.width/2,article.height/2);
        pointer.mousePress(item,start.x,start.y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,target.x,target.y,20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(item,target.x,target.y,Qt.LeftButton,Qt.NoModifier,0);
    }
    function ejectFrom(surface) {
        const r=surface.effectiveMountedGrip;
        need(r.width>0,"actual native lower mouth grip mapped");
        pointer.mouseClick(surface.contentItem,r.x+r.width/2,r.y+r.height/2,Qt.RightButton,Qt.NoModifier,0);
    }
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
            test.need(++test.ticks<85,"timeout phase "+test.phase);
            const menu=deck.px7TopMenu;
            const panel=test.find(deck.contentItem,"mediaDeckRightSidePanel");
            const mouth=test.find(deck.contentItem,"mediaDeckPx7MiniDisc");
            const owner=test.find(deck,"mediaDeckLooseDiscOwner");
            if (!menu?.glassSettled || !menu?.visible || !panel?.item || !mouth?.ready || !owner) return;
            if (mouth.portOnOutput.x<0) { deck.layoutPositionOutput=deck.screen.name; deck.panelLeftMargin=650; return; }
            const cap=menu.topLidCap;
            const mini=mouth.looseSurfaces[0], data=mouth.looseSurfaces[1];
            const mouthSurface=mouth.mountedMouthSurface;
            const key=test.find(deck.contentItem,"mediaDeckPx7CassetteEject");
            if (!cap?.enabled || !mouthSurface || !key) return;
            console.info("PX7_DUAL_PHASE",test.phase,"mini",mini.visible,mini.departureProgress,mini.departureClipped,mini.position,mini.departureTo,mini.portableLayer,mini.screen?.name,mini.warm,"data",data.visible,data.departureProgress,data.departureClipped,data.position,data.departureTo,data.portableLayer,data.screen?.name,data.warm);
            switch(test.phase) {
            case 0:
                if (!menu.entries.includes("stock:blank-minidisc")) return;
                menu.focusedEntry="stock:blank-minidisc";
                test.phase++;return;
            case 1:
                test.click(cap,Qt.RightButton);test.phase++;return;
            case 2:
                test.need(!!mini.token && !data.token,"first typed loose receipt");
                if (mini.departureClipped || mini.departureProgress<1) return;
                test.receipt=mini.token;
                menu.focusedEntry="stock:blank-dataplay";test.phase++;return;
            case 3:
                test.click(cap,Qt.RightButton);test.phase++;return;
            case 4:
                test.need(!!data.token && mini.token===test.receipt,"both loose exact receipts coexist");
                if (data.departureClipped || data.departureProgress<1) return;
                test.second=data.token;
                test.need(!menu.entries.includes("stock:blank-minidisc") && !menu.entries.includes("stock:blank-dataplay"),"both stock identities removed");
                test.need(mini.pose.x+mini.pose.width<=data.pose.x || data.pose.x+data.pose.width<=mini.pose.x
                    || mini.pose.y+mini.pose.height<=data.pose.y || data.pose.y+data.pose.height<=mini.pose.y,"both parked surfaces distinct");
                console.info("PX7_BEFORE_DRAG_MINI",mini.pose);test.dragInto(mini,mouth);console.info("PX7_AFTER_DRAG_MINI",mini.pose);test.phase++;return;
            case 5:
                test.need(mouth.loaded===test.receipt && !mini.token && data.token===test.second,"first exact receipt seats without consuming second");
                test.need(key.available && key.ejectTarget?.receipt===mouth.loaded && key.ejectTarget?.mode==="mounted-cartridge","exact mounted cartridge absent from physical Eject key");
                test.click(key,Qt.LeftButton);test.phase++;return;
            case 6:
                test.need(!mouth.loaded && mini.token===test.receipt && data.token===test.second,"first exact receipt ejects without touching second");
                if (mini.departureProgress<1) return;
                console.info("PX7_BEFORE_DRAG_DATA",data.pose);test.dragInto(data,mouth);console.info("PX7_AFTER_DRAG_DATA",data.pose);test.phase++;return;
            case 7:
                test.need(mouth.loaded===test.second && !data.token && mini.token===test.receipt,"second exact receipt seats without consuming first");
                test.need(key.available && key.ejectTarget?.receipt===mouth.loaded && key.ejectTarget?.mode==="mounted-cartridge","exact mounted cartridge absent from physical Eject key");
                test.click(key,Qt.LeftButton);test.phase++;return;
            case 8:
                test.need(!mouth.loaded && mini.token===test.receipt && data.token===test.second,"both exact receipts ultimately parked");
                console.info("PX7_DUAL_CARTRIDGE_NATIVE_PASS"); Qt.quit();return;
            }
        } catch(e) {console.error("PX7_DUAL_CARTRIDGE_NATIVE_FAIL",e,e.stack); Qt.exit(1);}
            finally { test.stepping=false; }
        }
    }
}
