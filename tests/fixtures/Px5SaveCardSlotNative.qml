import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.components as Components
import "widgets"
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen:false
        cordsVisible:false
        resizePreferencesEnabled:true
        desktopGearWorkspace:fixtureWorkspace
        selectedOutput:Quickshell.screens[0]
        panelWidth:360
        panelLeftMargin:255
        panelTopMargin:Number(Quickshell.env("PA_SD_SLOT_TOP") || "145")
        splitHifiPlayers:false
        anchors.top:true; anchors.left:true
    }
    // Real owner files, synthetic metadata, isolated runner data root only.
    Process {
        id:seed
        command:["/usr/bin/python3","-B","-c",
            "import sys,json,pathlib; p=pathlib.Path(sys.argv[1]); p.mkdir(parents=True,exist_ok=True); (p/'hi-fi-radio-favorites.json').write_text(json.dumps({'version':1,'stations':[{'id':'11111111-1111-1111-1111-111111111111','title':'Fixture Radio','artist':''}]})); (p/'hi-fi-library-favorites.json').write_text(json.dumps({'version':1,'tracks':[{'folder':'/test-only','path':'/test-only/silent.ogg','title':'Fixture Silent Track'}]})); (p/'hi-fi-docked-layout-v1.json').write_text(json.dumps({'version':1,'output':'FIXTURE-OTHER','width':2200,'height':1400,'caseHeight':400,'top':0,'x':120,'y':30,'tick':67,'locks':{'dimension':False,'position':False},'open':{'optical':True,'px6':False,'px7':False,'receiver':False,'tray':True}}))",
            Quickshell.dataDir]
        running:true
        onExited: code=> { if (code===0) deck.menuOpen=true; else Qt.exit(1); }
    }
    // The production workspace owns exactly one card unit. Exercise the
    // same identity gate in addition to the real pointer and deck owners.
    QtObject { id:fixtureWorkspace; property var saveCard:cardLoader.item?.unit ?? null; property var units:[] }
    property var cardStart: null
    property bool returned:false
    property real oldMouthX:0
    Loader {
        id: cardLoader
        active: !!witness.cardStart
        sourceComponent: ApolloSongLooseSaveCard {
            id: card
            unit: ({screen:deck.screen, position:witness.cardStart})
            workingMode:deck.mediaWorkOn(unit.screen)
            visualSocket:deck.saveCardVisualSocket
            onReturned: witness.returned=true
        }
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
    function require(ok,why) { if (!ok) throw Error(why); }
    property int phase:0
    property int ticks:0
    Timer {
        id: timer
        interval:250; running:true; repeat:true
        onTriggered: try {
            if (++witness.ticks>65) throw Error("timeout phase "+witness.phase);
            const mouth=find(deck.contentItem,"mediaDeckPx5SaveCardMouth");
            const frame=find(deck.contentItem,"mediaDeckHousingFrame");
            const socket=deck.saveCardVisualSocket;
            if (witness.phase===6) {
                const card=cardLoader.item;
                witness.require(card.assignedLabel===deck.deckModelName,"host closure lost same card label");
                witness.require(!card.visuallySeated && !card.storageMounted && !deck.saveCardStorageMounted
                    && deck.saveCardStorageRows.length===0,"closing host retained a card grant");
                witness.require(card.visible && card.looseLayerState.layer==="bottom","closed card must survive and return to desktop layer");
                pointer.mouseClick(card.cardGrip,25,30,Qt.RightButton,Qt.NoModifier,0);
                witness.require(witness.returned,"loose card return failed");
                console.warn("PX5_SD_SLOT_NATIVE_PASS",mouth.width,mouth.openingWidth);
                timer.running=false; Qt.quit(); return;
            }
            if (!mouth || !frame || !socket.visible || !socket.point) return;
            switch(witness.phase) {
            case 0:
                witness.require(mouth.parent===deck.contentItem && mouth.outwardUp,"slot is not outward-up on the deck");
                witness.require(mouth.openingWidth===61 && mouth.width===67 && mouth.height===9,"mouth has wrong SD fit");
                witness.require(mouth.x>=frame.x+deck.housingCornerCut && mouth.x+mouth.width<frame.x+frame.width/2,"slot not inside top left");
                witness.require(Math.abs(mouth.y+mouth.height-frame.y-6)<.1,"combined slot assembly not half-recessed");
                const title=find(deck.contentItem,"mediaDeckEngravedTitle");
                if (title?.visible) {
                    const titleTop=title.mapToItem(deck.contentItem,0,0).y;
                    witness.require(mouth.y+mouth.height<=titleTop+1,"slot collides with title: "+titleTop);
                }
                witness.require(Qt.colorEqual(mouth.inlayInk,Components.Colors.blue),"storage inlay not blue");
                witness.require(!deck.saveCardStorageMounted && deck.saveCardStorageRows.length===0,"unseated card exposes storage");
                witness.require(socket.point.y>=25,"fixture needs visible card edge");
                witness.cardStart=Qt.point(socket.point.x-30,Math.max(0,socket.point.y-96));
                witness.phase=1; return;
            case 1: {
                const card=cardLoader.item;
                if (!card?.visible || !card.visualSocketReady) return;
                const grip=card.cardGrip;
                const delta=socket.point.y-76-card.cardPosition.y;
                pointer.mousePress(grip,25,65,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(grip,25,65+delta,10,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(grip,25,65,Qt.LeftButton,Qt.NoModifier,0);
                witness.phase=2; return;
            }
            case 2: {
                const card=cardLoader.item;
                witness.require(card.visuallySeated && card.cardGrip.height===16,"not seated/clipped after real drag");
                witness.require(Math.abs(card.cardPosition.x+30-socket.point.x)<.1 && Math.abs(card.cardPosition.y+16-socket.point.y)<.1,"visual fit lost mount datum");
                if (!deck.saveCardStorageRows.some(row=>row.title==="Fixture Radio") || !deck.saveCardStorageRows.some(row=>row.title==="Fixture Silent Track")) return;
                witness.require(card.assignedLabel===deck.deckModelName,"accepted card label not assigned");
                witness.require(card.storageMounted && deck.saveCardStorageMounted && deck.saveCardStorageRows.some(row=>row.title==="Saved position" && row.detail==="120, 30"),"confirmed storage owner records missing");
                witness.require(!JSON.stringify(deck.saveCardStorageRows).includes("/test-only"),"raw library path leaked");
                witness.require(!deck.releaseSaveCardStorage({}) && !deck.openSaveCardStorageView({}),"wrong card revoked or reopened view");
                const close=find(deck.contentItem,"mediaDeckPx5StorageClose");
                witness.require(close?.visible,"storage screen did not open");
                pointer.mouseClick(close,close.width/2,close.height/2,Qt.LeftButton,Qt.NoModifier,0);
                witness.require(!deck.saveCardStorageViewOpen && deck.saveCardStorageMounted,"close view should retain grant");
                pointer.mouseClick(card.cardGrip,25,8,Qt.LeftButton,Qt.NoModifier,0);
                witness.require(deck.saveCardStorageViewOpen,"seated card left click failed to reopen inventory");
                witness.oldMouthX=socket.point.x;
                deck.panelLeftMargin+=15;
                witness.phase=3; return;
            }
            case 3: {
                const card=cardLoader.item;
                if (Math.abs(socket.point.x-witness.oldMouthX)<1) return;
                witness.require(card.visuallySeated && Math.abs(card.cardPosition.x+30-socket.point.x)<.1,"seated card failed to follow host");
                pointer.mouseClick(card.cardGrip,25,8,Qt.RightButton,Qt.NoModifier,0);
                witness.phase=4; return;
            }
            case 4: {
                const card=cardLoader.item;
                witness.require(!card.visuallySeated && card.cardGrip.height===76,"right-click failed to eject");
                witness.require(card.assignedLabel===deck.deckModelName,"eject lost exact assigned card label");
                witness.require(!card.storageMounted && !deck.saveCardStorageMounted && !deck.saveCardStorageViewOpen && deck.saveCardStorageRows.length===0,"ejected card retained data view");
                // Reinsert and verify a disappearing host independently
                // revokes access (the actual pointer insertion/eject was
                // already witnessed above).
                card.keepOnOutput(socket.point.x-30,socket.point.y-76,true);
                witness.require(card.tryVisualSeat() && deck.saveCardStorageMounted,"reinsert failed");
                witness.phase=5; return;
            }
            case 5:
                witness.require(deck.saveCardStorageMounted,"reinsert did not persist exact grant");
                deck.menuOpen=false;
                witness.phase=6; return;
            }
        } catch(e) { console.error("PX5_SD_SLOT_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
