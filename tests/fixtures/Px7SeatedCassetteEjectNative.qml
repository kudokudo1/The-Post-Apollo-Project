import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components/MediaCassettePhysical.js" as Physical

ShellRoot {
    id: proof
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: 480
        panelLeftMargin: 200
        splitHifiPlayers: false
        rightSidePanelOpen: true
        anchors.top: true
        anchors.left: true
    }
    readonly property bool cramped: Quickshell.env("PA_PX7_EJECT_CRAMPED") === "1"
    property int phase: 0
    property int attempts: 0
    property var inserted: null
    property var browsing: null
    function named(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children ?? []) {
            const hit=named(child,name); if (hit) return hit;
        }
        return null;
    }
    function require(ok,why) { if (!ok) throw Error(why); }
    Timer {
        interval: 200
        repeat: true
        running: true
        onTriggered: try {
            if (++proof.attempts>110) throw Error("timeout");
            const slot=proof.named(deck.contentItem,"mediaDeckPx7CassetteSlot");
            const key=proof.named(deck.contentItem,"mediaDeckPx7CassetteEject");
            const capture=proof.named(deck.contentItem,"mediaDeckTakeCapture");
            if (proof.cramped && proof.phase===1 && proof.attempts%5===0)
                console.info("PX7_CRAMPED_GEOMETRY", deck.panelTopMargin, deck.recorderControlsReady,
                    deck.rightSidePanelCanOpen, key?.visible,slot?.bayFitScale,slot?.y,slot?.height,
                    deck.dragScreenTop,deck.shadowOutputHeight,deck.recorderFullTapeRoom);
            if (!slot || !key?.visible || !capture || !deck.recorderControlsReady || (proof.phase===0 && slot.bayFitScale<=0)) return;
            if (proof.phase===0) {
                // Synthetic immutable receipts; no actual folder access or
                // media data. The existing actual loose carrier parks them.
                proof.inserted=Physical.issue("/fixture/Inserted",slot.bayFitScale*.8);
                proof.browsing=Physical.issue("/fixture/Browsing",slot.bayFitScale*.8);
                proof.require(proof.inserted && proof.browsing,"receipt issuance");
                slot.physicalTape=proof.inserted;
                slot.transferred=slot.awaitingFeed=false;
                slot.place(slot.seatDepth,2);
                deck.px7Magazine=[proof.browsing];
                deck.px7MagazineSelectedId=proof.browsing.id;
                if (proof.cramped) deck.panelTopMargin=450;
            } else if (proof.phase===1) {
                if (proof.cramped && deck.recorderFullTapeRoom) {
                    if (deck.panelTopMargin>=1000) throw Error("could not exercise cramped geometry");
                    deck.panelTopMargin+=12;
                    return;
                }
                if (!proof.cramped && !deck.recorderFullTapeRoom) return;
                const departure=deck.px7CassetteDeparture(proof.inserted);
                proof.require(departure && departure.destination.x>=0 && departure.destination.y>=0
                    && departure.destination.x+proof.inserted.width<=deck.screen.width
                    && departure.destination.y+proof.inserted.height<=deck.screen.height,
                    "exact eject has a reachable output destination");
                if (proof.cramped) proof.require(deck.px7EjectOnlyMouth && !deck.recorderFullTapeRoom,
                    "cramped mouth must still offer eject");
                proof.require(key.available && key.ejectTarget.receipt===proof.inserted
                    && deck.px7CassetteAtMouth===proof.inserted && deck.px7MagazineSelection===proof.browsing,
                    "mounted key must target inserted cassette despite browsing selection");
                capture.phase="recording";
            } else if (proof.phase===2) {
                proof.require(!key.available && slot.physicalTape===proof.inserted
                    && deck.px7Magazine.includes(proof.browsing),"recording preserves both owned receipts");
                capture.phase="idle";
            } else if (proof.phase===3) {
                proof.require(key.available,"physical Eject key did not become available");
                pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,20);
            } else if (proof.phase===4) {
                proof.require(slot.transferred && slot.physicalTape===proof.inserted
                    && !deck.px7CassetteAtMouth && deck.px7Magazine.length===1
                    && deck.px7Magazine[0]===proof.browsing && !key.available,
                    "Eject must park exact inserted receipt; other cassette remains stored");
                console.info("PX7_SEATED_CASSETTE_EJECT_NATIVE_PASS",proof.cramped ? "CRAMPED" : "NORMAL");
                stop();Qt.quit();return;
            }
            proof.phase++;
        } catch(error) {
            console.error("PX7_SEATED_CASSETTE_EJECT_NATIVE_FAIL",proof.phase,String(error));
            stop();Qt.exit(1);
        }
    }
}
