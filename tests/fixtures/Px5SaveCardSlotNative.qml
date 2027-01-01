import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.components as Components
import "widgets"
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    readonly property string volumeFixture: Quickshell.env("PA_PX5_CARD_FIXTURE_DATA") || ""
    readonly property bool mountedVolumeTest: !!volumeFixture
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
        px5StorageBaseDirectory: witness.volumeFixture || Quickshell.dataDir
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
    // Use the actual workspace summon entry point, Variants and inventory.
    ApolloSongGearWorkspace {
        id: fixtureWorkspace
        deck: deck
    }
    readonly property var cardInventory: fixtureWorkspace.saveCardInventory
    property var firstUnit: null
    property var secondUnit: null
    property var firstWindow: null
    property real oldMouthX:0
    property bool wroteCard: false
    function cardWindow(unit) {
        return fixtureWorkspace.saveCardWindows.find(window=>window.unit===unit) ?? null;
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
                const card=witness.cardWindow(witness.firstUnit);
                witness.require(card.assignedLabel===deck.deckModelName,"host closure lost same card label");
                witness.require(!card.visuallySeated && !card.storageMounted && !deck.saveCardStorageMounted
                    && deck.saveCardStorageRows.length===0,"closing host retained a card grant");
                witness.require(card.visible && card.looseLayerState.layer==="bottom","closed card must survive and return to desktop layer");
                pointer.mouseClick(card.cardGrip,25,30,Qt.RightButton,Qt.NoModifier,0);
                witness.require(!witness.cardInventory.active(witness.firstUnit),"loose card return failed");
                witness.require(witness.cardInventory.association(witness.firstUnit)?.label===deck.deckModelName
                    && !witness.cardInventory.active(witness.firstUnit),"returned card lost owned association");
                witness.require(witness.cardInventory.active(witness.secondUnit),"return removed independent blank");
                witness.require(fixtureWorkspace.summonSaveCard(deck.screen,Qt.rect(894,444,120,100))
                    && witness.cardInventory.active(witness.firstUnit),"resummon did not restore exact card");
                witness.phase=7; return;
            }
            if (witness.phase===7) {
                const card=witness.cardWindow(witness.firstUnit);
                if (!card?.visible) return;
                witness.require(card.unit===witness.firstUnit && card.assignedLabel===deck.deckModelName
                    && !card.storageMounted,"resummoned receipt or label changed or improperly regained grant");
                witness.require(witness.cardWindow(witness.secondUnit)?.unit===witness.secondUnit && witness.cardWindow(witness.secondUnit)?.assignedLabel==="","second blank contaminated");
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
                if (witness.mountedVolumeTest) {
                    if (!deck.px5CardBacked) return;
                    witness.require(!deck.px5StorageFolder && !deck.favoriteStoreReady && deck.favoriteStations.length===0,"card data visible while unmounted");
                }
                witness.require(socket.point.y>=25,"fixture needs visible card edge");
                witness.require(fixtureWorkspace.summonSaveCard(deck.screen,
                    Qt.rect(socket.point.x-36,Math.max(6,socket.point.y-102),120,100)),"first card summon failed");
                witness.firstUnit=witness.cardInventory.activeCards[0];
                if (witness.mountedVolumeTest) witness.require(witness.firstUnit.receiptId===socket.volumeReceiptId,"persistent card identity not reissued");
                witness.phase=1; return;
            case 1: {
                const card=witness.cardWindow(witness.firstUnit);
                if (!card?.visible || !card.visualSocketReady) {
                    if(witness.ticks%8===0) console.warn("CARD_DEBUG",witness.firstUnit?.receiptId,fixtureWorkspace.saveCardWindows.length,
                        fixtureWorkspace.saveCardWindows.map(w=>[w.unit?.receiptId,w.unit===witness.firstUnit,w.visible,w.visualSocketReady,
                            !!w.visualSocket,w.unit?.screen===deck.screen,witness.cardInventory.active(w.unit)]));
                    return;
                }
                if (!witness.secondUnit) {
                    witness.firstWindow=card;
                    witness.require(fixtureWorkspace.summonSaveCard(deck.screen,Qt.rect(894,444,120,100)),"independent blank spawn failed");
                    witness.secondUnit=witness.cardInventory.activeCards[1];
                    witness.require(witness.firstUnit!==witness.secondUnit && witness.firstUnit.receiptId!==witness.secondUnit.receiptId,"duplicated exact identity");
                    return;
                }
                witness.require(card===witness.firstWindow,"second spawn recreated first card window");
                const grip=card.cardGrip;
                const dx=socket.point.x-card.cardPosition.x-30;
                const dy=socket.point.y-card.cardPosition.y-70;
                pointer.mousePress(grip,30,35,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(grip,30+dx,35+dy,10,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(grip,30,35,Qt.LeftButton,Qt.NoModifier,0);
                witness.phase=2; return;
            }
            case 2: {
                const card=witness.cardWindow(witness.firstUnit);
                witness.require(card.visuallySeated && card.cardGrip.height===16 && card.atFeedAngle(card.cardAngle) && card.exposureOffset===60,"not seated/clipped after real drag");
                witness.require(Math.abs(card.cardPosition.x-30-socket.point.x)<.1 && Math.abs(card.cardPosition.y-socket.point.y)<.1,"visual fit lost mount datum");
                if (!deck.saveCardStorageRows.some(row=>row.title==="Fixture Radio") || !deck.saveCardStorageRows.some(row=>row.title==="Fixture Silent Track")) return;
                witness.require(card.assignedLabel===deck.deckModelName,"accepted card label not assigned");
                witness.require(witness.cardWindow(witness.secondUnit)?.unit===witness.secondUnit && witness.cardWindow(witness.secondUnit)?.assignedLabel===""
                    && !witness.cardWindow(witness.secondUnit)?.visualSocketReady && !witness.cardWindow(witness.secondUnit)?.storageMounted,"second blank incorrectly accesses assigned owner");
                witness.require(card.storageMounted && deck.saveCardStorageMounted && deck.saveCardStorageRows.some(row=>row.title==="Saved position" && row.detail==="120, 30"),"confirmed storage owner records missing");
                witness.require(!JSON.stringify(deck.saveCardStorageRows).includes("/test-only"),"raw library path leaked");
                if (witness.mountedVolumeTest) {
                    const store=find(deck.contentItem,"mediaDeckLibraryFavoriteStore") || find(deck,"mediaDeckLibraryFavoriteStore");
                    // The exact live QML store owns writes, not the card artwork.
                    witness.require(deck.px5StorageFolder===witness.volumeFixture+"/save-card-volumes/"+socket.volumeReceiptId.split(":").pop(),"store not mounted on exact durable directory");
                    witness.require(store && store.ready,"mounted store unavailable");
                    if (!store.tracks.some(row=>row.title==="Written on Card")) {
                        witness.require(store.toggle({folder:"/test-only",path:"/test-only/new.ogg",title:"Written on Card"}),"mounted store write rejected");
                    } else console.info("PX5_CARD_VOLUME_RESTART_PASS",witness.firstUnit.receiptId);
                    witness.wroteCard=true;
                }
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
                const card=witness.cardWindow(witness.firstUnit);
                if (Math.abs(socket.point.x-witness.oldMouthX)<1) return;
                witness.require(card.visuallySeated,"moving host released card: "+card.visualSocketReady+" "+card.storageMounted+" "+!!card.visualSocket);
                if (Math.abs(card.cardPosition.x-30-socket.point.x)>=.1) {
                    if (witness.ticks%4===0) console.warn("CARD_FOLLOW_DEBUG",card.cardPosition.x,socket.point.x,card.visualSocket?.point.x,card.storageMounted);
                    return;
                }
                pointer.mouseClick(card.cardGrip,25,8,Qt.RightButton,Qt.NoModifier,0);
                witness.phase=4; return;
            }
            case 4: {
                const card=witness.cardWindow(witness.firstUnit);
                witness.require(!card.visuallySeated && card.cardGrip.height===76,"right-click failed to eject");
                witness.require(card.assignedLabel===deck.deckModelName,"eject lost exact assigned card label");
                const engraving=find(card.cardGrip,"saveCardAssignedLabel");
                const blankEngraving=find(witness.cardWindow(witness.secondUnit)?.cardGrip,"saveCardAssignedLabel");
                witness.require(engraving?.visible && engraving.text===deck.deckModelName
                    && engraving.font.family==="GohuFont 11 Nerd Font Mono","assigned engraving is not shared Gohu text");
                witness.require(blankEngraving && !blankEngraving.visible && blankEngraving.text==="","blank card acquired an engraving");
                witness.require(!witness.cardInventory.slotFor(witness.secondUnit),"eject permitted duplicate owner association");
                witness.require(!card.storageMounted && !deck.saveCardStorageMounted && !deck.saveCardStorageViewOpen && deck.saveCardStorageRows.length===0,"ejected card retained data view");
                if (witness.mountedVolumeTest) witness.require(!deck.px5StorageFolder && !deck.favoriteStoreReady && deck.favoriteStations.length===0,"eject retained storage source");
                // Reinsert and verify a disappearing host independently
                // revokes access (the actual pointer insertion/eject was
                // already witnessed above).
                card.cardGrip.rotation=card.feedAngle;
                card.keepOnOutput(socket.point.x+30,socket.point.y,true);
                witness.require(card.tryVisualSeat() && deck.saveCardStorageMounted,"reinsert failed");
                witness.phase=5; return;
            }
            case 5:
                witness.require(deck.saveCardStorageMounted,"reinsert did not persist exact grant");
                if (witness.mountedVolumeTest && !deck.saveCardStorageRows.some(row=>row.title==="Written on Card")) return;
                deck.menuOpen=false;
                witness.phase=6; return;
            }
        } catch(e) { console.error("PX5_SD_SLOT_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
