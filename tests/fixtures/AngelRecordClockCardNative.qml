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
                const clock=test.find(pane,"angelRecordClockButton");
                const manual=test.find(pane,"angelRecordManualButton");
                const input=test.find(pane,"angelManualDigitsInput");
                if (!clock || !manual || !input || !clock.visible || !manual.visible) return;
                const buttons=[clock,manual];
                if (test.phase===0) {
                    if (!AngelObservationsStore.writable || !clock.available) return;
                    for (const button of buttons) {
                        const art=test.find(button,"saveButtonCardArtwork");
                        const caption=test.find(button,"saveActionCaption");
                        if (!art?.artworkReady) return;
                        test.need(art.visible && art.width>0 && art.height>0 &&
                            art.rotation===0 && String(art.source).endsWith("save-card.svg"),"real upright shared card");
                        test.need(!caption.visible && caption.width===0 && !button.showLabel,
                            "icon-only visible presentation");
                        test.need(button.width===34 && button.height===34,"square record geometry");
                        test.need(button.Accessible.name===button.label && caption.text===button.label,
                            "original accessible/tooltip action name");
                        const corner=art.mapToItem(button,0,0);
                        test.need(Math.abs(corner.x+art.width/2-button.width/2)<1
                            &&Math.abs(corner.y+art.height/2-button.height/2)<1
                            &&art.width<=button.width&&art.height<=button.height,"centered card fit");
                    }
                    test.need(AngelObservationsStore.total===0 && !manual.available,
                        "empty synthetic journal and invalid manual guard");
                    pointer.mouseClick(manual,17,17,Qt.LeftButton,Qt.NoModifier,0);
                    test.need(AngelObservationsStore.total===0,"disabled manual record refused");
                    pointer.mouseMove(clock,17,17,20,Qt.NoButton,Qt.NoModifier);
                    test.need(clock.hovered && test.find(clock,"saveButtonCardArtwork").parent.showToolTip,
                        "clock hover retains Record Now tooltip");
                    test.need(pointer.mouseClick(clock,17,17,Qt.LeftButton,Qt.NoModifier,0),"actual clock record pointer");
                    test.phase++; return;
                }
                if (test.phase===1) {
                    if (!AngelObservationsStore.writable || AngelObservationsStore.total!==1) return;
                    test.need(AngelObservationsStore.observations[0].captureMode==="clock","exact existing clock operation");
                    test.need(test.find(clock,"saveButtonCardArtwork").rotation===0 && clock.available,
                        "momentary record does not assert saved latch");
                    test.need(pointer.mouseClick(input,input.width/2,input.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual manual input focus");
                    pointer.keyClick(Qt.Key_3,Qt.NoModifier,0);
                    pointer.keyClick(Qt.Key_4,Qt.NoModifier,0);
                    pointer.keyClick(Qt.Key_7,Qt.NoModifier,0);
                    test.need(input.text==="347" && manual.available,"native valid manual digits admit existing action");
                    pointer.mouseMove(manual,17,17,20,Qt.NoButton,Qt.NoModifier);
                    test.need(manual.hovered && test.find(manual,"saveButtonCardArtwork").parent.showToolTip,
                        "manual hover retains Record Entry tooltip");
                    test.need(pointer.mouseClick(manual,17,17,Qt.LeftButton,Qt.NoModifier,0),"actual manual entry pointer");
                    test.phase++;return;
                }
                if (!AngelObservationsStore.writable || AngelObservationsStore.total!==2) return;
                test.need(AngelObservationsStore.observations.some(row=>row.captureMode==="clock")
                    &&AngelObservationsStore.observations.some(row=>row.captureMode==="manual"&&row.digits==="347"),
                    "independent exact manual and clock operations");
                test.need(input.text===""&&!manual.available,"manual entry cleared and disabled after save");
                test.need(test.find(manual,"saveButtonCardArtwork").rotation===0,"manual remains a momentary record action");
                pane.currentEpochMs=NaN;
                test.need(!clock.available,"unavailable clock candidate");
                pointer.mouseClick(clock,17,17,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseClick(manual,17,17,Qt.LeftButton,Qt.NoModifier,0);
                test.need(AngelObservationsStore.total===2 && AngelObservationsStore.writable,"no disabled record");
                console.info("ANGEL_RECORD_CLOCK_CARD_NATIVE_PASS");
                Qt.exit(0);
            } catch (e) { console.error("ANGEL_RECORD_CLOCK_CARD_NATIVE_FAIL",e,e.stack);Qt.exit(1); }
        }
    }
}
