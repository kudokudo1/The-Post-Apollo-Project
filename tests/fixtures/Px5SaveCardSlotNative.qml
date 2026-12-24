import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "widgets"
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen:true
        selectedOutput:Quickshell.screens[0]
        panelWidth:360
        panelLeftMargin:255
        panelTopMargin:Number(Quickshell.env("PA_SD_SLOT_TOP") || "145")
        splitHifiPlayers:false
        anchors.top:true; anchors.left:true
    }
    property var cardStart: null
    property bool returned:false
    property real oldMouthX:0
    Loader {
        id: cardLoader
        active: !!witness.cardStart
        sourceComponent: ApolloSongLooseSaveCard {
            id: card
            unit: ({screen:deck.screen, position:witness.cardStart})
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
        interval:250; running:true; repeat:true
        onTriggered: try {
            if (++witness.ticks>65) throw Error("timeout phase "+witness.phase);
            const mouth=find(deck.contentItem,"mediaDeckPx5SaveCardMouth");
            const frame=find(deck.contentItem,"mediaDeckHousingFrame");
            const socket=deck.saveCardVisualSocket;
            if (!mouth || !frame || !socket.visible || !socket.point) return;
            switch(witness.phase) {
            case 0:
                witness.require(mouth.parent===deck.contentItem && mouth.outwardUp,"slot is not outward-up on the deck");
                witness.require(mouth.openingWidth===61 && mouth.width===67 && mouth.height===9,"mouth has wrong SD fit");
                witness.require(mouth.x>=frame.x+deck.housingCornerCut && mouth.x+mouth.width<frame.x+frame.width/2,"slot not inside top left");
                witness.require(mouth.y<frame.y && mouth.y+mouth.height<=frame.y+5,"slot collides with title");
                witness.require(Qt.colorEqual(mouth.inlayInk,Components.Colors.blue),"storage inlay not blue");
                witness.require(!mouth.insertEnabled && !mouth.ejectEnabled && !mouth.actionReceipt,"visual slot has real media operation");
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
                witness.require(!card.visuallySeated && card.cardGrip.height===76,"right-click failed to visually eject");
                pointer.mouseClick(card.cardGrip,25,30,Qt.RightButton,Qt.NoModifier,0);
                witness.require(witness.returned,"loose card return failed");
                console.warn("PX5_SD_SLOT_NATIVE_PASS",mouth.width,mouth.openingWidth,socket.point);
                Qt.quit();
                return;
            }
            }
        } catch(e) { console.error("PX5_SD_SLOT_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
