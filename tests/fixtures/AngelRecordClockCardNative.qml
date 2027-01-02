import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.time
import "widgets"

ShellRoot {
    id: test
    TestEvent { id: pointer }
    property int phase: 0
    property int ticks: 0
    function need(ok,msg) { if (!ok) throw Error(msg); }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {
            const found=find(child,name);
            if (found) return found;
        }
        return null;
    }
    Window {
        width: 420; height: 720; visible: true
        AngelPane { id: pane; anchors.fill: parent; currentEpochMs: Date.now() }
    }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            try {
                test.need(++test.ticks<45,"timeout "+test.phase);
                const button=test.find(pane,"angelRecordClockButton");
                if (!button || !button.visible) return;
                if (test.phase===0) {
                    if (!AngelObservationsStore.writable || !button.available) return;
                    const art=test.find(button,"saveButtonCardArtwork");
                    const caption=test.find(button,"saveActionCaption");
                    if (!art?.artworkReady) return;
                    test.need(AngelObservationsStore.total===0,"unexpected nonempty synthetic journal");
                    test.need(art.visible && art.width>0 && art.height>0 &&
                        art.rotation===0 && String(art.source).endsWith("save-card.svg"),"real upright shared card");
                    test.need(caption?.visible && caption.text==="RECORD NOW" &&
                        caption.width>=caption.implicitWidth-1,"full caption");
                    test.need(button.width===113 && button.height===34,"original geometry");
                    test.need(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual record pointer");
                    test.phase++; return;
                }
                if (!AngelObservationsStore.writable || AngelObservationsStore.total!==1) return;
                test.need(AngelObservationsStore.observations[0].captureMode==="clock","exact existing clock operation");
                const art=test.find(button,"saveButtonCardArtwork");
                test.need(art.rotation===0 && button.available,"momentary record does not assert a saved latch");
                // An unavailable clock candidate must refuse actual pointer.
                pane.currentEpochMs=NaN;
                test.need(!button.available,"unavailable clock candidate");
                pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0);
                test.need(AngelObservationsStore.total===1 && AngelObservationsStore.writable,"no disabled record");
                console.info("ANGEL_RECORD_CLOCK_CARD_NATIVE_PASS");
                Qt.exit(0);
            } catch (e) { console.error("ANGEL_RECORD_CLOCK_CARD_NATIVE_FAIL",e,e.stack);Qt.exit(1); }
        }
    }
}
