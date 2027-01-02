import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.time
import "widgets"

ShellRoot {
    id: test
    TestEvent { id: pointer }
    readonly property var screen:Quickshell.screens[0]
    property bool hostOpen:true
    property var firstUnit:null
    property var secondUnit:null
    property int phase:0
    property int ticks:0
    property bool stepping:false
    function need(ok,msg) { if(!ok) throw Error(msg); }
    function windowFor(unit) { return cards.instances.find(w=>w.unit===unit) ?? null; }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {
            const found=find(child,name);
            if (found) return found;
        }
        return null;
    }
    function dragInto(card) {
        const g=card.cardGrip, dx=angelPort.mouthPoint.x-card.cardPosition.x-30;
        const dy=angelPort.mouthPoint.y-card.cardPosition.y-card.flatEdgeY;
        pointer.mousePress(g,30,35,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(g,30+dx,35+dy,15,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(g,30,35,Qt.LeftButton,Qt.NoModifier,0);
    }
    Process {
        id: seed
        command:["/usr/bin/python3","-B","-c",
            "import json,pathlib,sys; p=pathlib.Path(sys.argv[1]);p.mkdir(parents=True,exist_ok=True); f=p/'angel-observations-v1.json'; f.write_text(json.dumps({'version':1,'nextId':3,'observations':[{'id':'a1','digits':'0222','observedAtMs':1793802120000,'displayTime':'2:22 PM','zoneId':'America/New_York','utcOffsetMinutes':-300,'displayCalibrationMs':123,'captureMode':'clock','note':'PRIVATE_SYNTHETIC_NOTE'},{'id':'a2','digits':'347','observedAtMs':1793802120001,'displayTime':'3:47 PM','zoneId':'UTC','utcOffsetMinutes':0,'displayCalibrationMs':0,'captureMode':'manual','errMarked':True}]})); (p/'synthetic-baseline').write_bytes(f.read_bytes())",
            Quickshell.dataDir]
        running:true
        onExited: code=> { if(code===0) AngelObservationsStore.reloadFromDisk(); else Qt.exit(1); }
    }
    Process {
        id: verify
        command:["/usr/bin/python3","-B","-c",
            "import pathlib,sys;p=pathlib.Path(sys.argv[1]);assert (p/'angel-observations-v1.json').read_bytes()==(p/'synthetic-baseline').read_bytes();assert not (p/'angel-note-draft-v1.json').exists()",
            Quickshell.dataDir]
        onExited: code=> {
            if(code===0) { console.info("ANGEL_SD_CARD_NATIVE_PASS");Qt.quit(); }
            else Qt.exit(1);
        }
    }
    ApolloSongSaveCardInventory {
        id: cardInventory
        slots:[angelPort.saveCardVisualSocket]
    }
    AngelSaveCardStorage {
        id:angelPort
        inventory:cardInventory
        observationOwner:AngelObservationsStore
        screen:test.screen
        hostVisible:test.hostOpen
        openingWidth:61
        mouthPoint:Qt.point(530,300)
    }
    PanelWindow {
        id:viewSurface
        screen:test.screen
        visible:test.hostOpen && !!test.screen
        anchors { top:true; left:true }
        margins { top:300; left:500 }
        implicitWidth:320;implicitHeight:200
        color:"transparent"
        AngelSaveCardStorageView { id:view; anchors.fill:parent; owner:angelPort }
    }
    Variants {
        id:cards
        model:cardInventory.activeCards
        ApolloSongLooseSaveCard {
            required property var modelData
            unit:modelData
            inventory:cardInventory
            visualSocket:cardInventory.slotFor(modelData)
            workingMode:test.hostOpen
            onReturned:cardInventory.returnCard(modelData)
        }
    }
    Timer {
        interval:250;running:true;repeat:true
        onTriggered: {
            if(test.stepping)return;
            test.stepping=true;
            try {
                test.need(++test.ticks<80,"timeout "+test.phase);
                if (!test.screen || AngelObservationsStore.storageState!=="ready") return;
                switch(test.phase) {
                case 0:
                    test.need(AngelObservationsStore.total===2,"private synthetic committed owner not read");
                    test.need(!angelPort.saveCardStorageMounted && !view.visible && !angelPort.saveCardStorageRows.length,"unmounted rows exposed");
                    test.need(cardInventory.summon(test.screen,Qt.point(500,155)),"summon first");
                    test.firstUnit=cardInventory.activeCards[0];test.phase++;return;
                case 1: {
                    const card=test.windowFor(test.firstUnit);
                    if(!card?.visible || !card.visualSocketReady)return;
                    test.need(cardInventory.summon(test.screen,Qt.point(850,160)),"summon second");
                    test.secondUnit=cardInventory.activeCards[1];
                    test.need(test.firstUnit!==test.secondUnit,"duplicate card identity");
                    test.dragInto(card);test.phase++;return;
                }
                case 2: {
                    const card=test.windowFor(test.firstUnit), second=test.windowFor(test.secondUnit);
                    if(!second?.visible)return;
                    test.need(card.visuallySeated && card.storageMounted && angelPort.saveCardStorageMounted && view.visible,"actual card failed scoped mount");
                    test.need(card.assignedLabel==="ANGEL" && !second.assignedLabel && !second.visualSocketReady && !second.storageMounted,"wrong card admitted");
                    const rows=angelPort.saveCardStorageRows;
                    const rendered=test.find(view,"angelSaveCardStorageRows");
                    test.need(rendered?.visible && rendered.count===rows.length,"actual owner view model is not mounted");
                    const encoded=JSON.stringify(rows);
                    test.need(rows.length===3 && rows[1].title==="347" && rows[1].detail==="3:47 PM / MANUAL / ERR" && rows[2].title==="0222","scoped committed digits are not rendered exactly");
                    test.need(!encoded.includes("PRIVATE_SYNTHETIC_NOTE") && !encoded.includes("observedAtMs") && !encoded.includes("America/New_York")
                        && !encoded.includes("a1") && !encoded.includes("displayCalibrationMs"),"private journal fields leaked");
                    test.need(!angelPort.releaseStorage(second) && !angelPort.openStorageView(second),"wrong card action succeeded");
                    const close=test.find(view,"angelSaveCardStorageClose");
                    test.need(!!close && close.visible,"actual close view missing");
                    pointer.mouseClick(close,close.width/2,close.height/2,Qt.LeftButton,Qt.NoModifier,0);
                    test.need(!view.visible && angelPort.saveCardStorageMounted && !angelPort.saveCardStorageRows.length,"close view changed lease or exposed rows");
                    pointer.mouseClick(card.cardGrip,25,8,Qt.LeftButton,Qt.NoModifier,0);
                    test.need(view.visible && angelPort.saveCardStorageRows.length===3,"actual seated card did not reopen view");
                    pointer.mouseClick(card.cardGrip,25,8,Qt.RightButton,Qt.NoModifier,0);
                    test.phase++;return;
                }
                case 3: {
                    const card=test.windowFor(test.firstUnit);
                    test.need(!card.visuallySeated && !card.storageMounted && !angelPort.saveCardStorageMounted && !view.visible && !angelPort.saveCardStorageRows.length,"physical eject retained grant");
                    test.need(card.assignedLabel==="ANGEL","same returned identity lost association");
                    pointer.mouseClick(card.cardGrip,25,30,Qt.RightButton,Qt.NoModifier,0);
                    test.need(!cardInventory.active(test.firstUnit) && cardInventory.active(test.secondUnit),"return changed wrong card");
                    test.need(cardInventory.summon(test.screen,Qt.point(500,155)) && cardInventory.active(test.firstUnit),"same assigned receipt must reissue");
                    test.phase++;return;
                }
                case 4: {
                    const card=test.windowFor(test.firstUnit);
                    if(!card?.visible || !card.visualSocketReady)return;
                    test.dragInto(card);test.phase++;return;
                }
                case 5:
                    test.need(angelPort.saveCardStorageMounted && view.visible,"same card failed remount");
                    test.hostOpen=false;test.phase++;return;
                case 6: {
                    const card=test.windowFor(test.firstUnit);
                    test.need(!card.visuallySeated && !angelPort.saveCardStorageMounted && !view.visible && !angelPort.saveCardStorageRows.length
                        && card.visible && card.assignedLabel==="ANGEL" && card.looseLayerState.layer==="bottom","closing host retained grant or removed card");
                    repeat=false;verify.running=true;return;
                }
                }
            } catch(e){console.error("ANGEL_SD_CARD_NATIVE_FAIL",e,e.stack);Qt.exit(1);}
            finally{test.stepping=false;}
        }
    }
}
