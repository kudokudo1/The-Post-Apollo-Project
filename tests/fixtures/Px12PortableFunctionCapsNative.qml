import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/MediaDeckUtilityCaps.js" as Caps
ShellRoot {
    id: proof
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: 480
        panelLeftMargin: 650
        splitHifiPlayers: false
        keyboardPreviewOpen: true
        px2Open: true
        anchors.top: true
        anchors.left: true
    }
    property int phase: 0
    property int attempts: 0
    property int waitTicks: 0
    function named(item,name,predicate=null) {
        if (!item) return null;
        if (item.objectName===name && (!predicate || predicate(item))) return item;
        for (const child of item.children ?? []) {
            const result=named(child,name,predicate); if (result) return result;
        }
        return null;
    }
    function require(ok,msg) { if (!ok) throw Error(msg); }
    function settled(ok,msg) {
        if (ok) { waitTicks=0; return true; }
        if (++waitTicks>=7) throw Error(msg);
        return false;
    }
    function click(item,button) {
        require(item?.visible,"missing physical click target");
        pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,20);
    }
    Timer {
        interval: 350
        repeat: true
        running: true
        onTriggered: try {
            if (++proof.attempts>120) throw Error("timeout");
            const p1=proof.named(deck.contentItem,"mediaDeckKeyboardBed",item=>item.modelMark==="PX//1");
            const p2=proof.named(deck.contentItem,"mediaDeckKeyboardBed",item=>item.modelMark==="PX//2");
            const l1=proof.named(deck.contentItem,"mediaDeckPx1CapResetLever");
            const l2=proof.named(deck.contentItem,"mediaDeckPx2CapResetLever");
            if (!p1?.visible || !p2?.visible || !l1?.visible || !l2?.visible) return;
            const a=proof.named(p1,"mediaDeckUtilityCapInput_27");
            const b=proof.named(p2,"mediaDeckNoteCapInput_32");
            const long=proof.named(p1,"mediaDeckNoteCapInput_32");
            const secondLong=proof.named(p1,"mediaDeckNoteCapInput_33");
            const small=proof.named(p2,"mediaDeckNoteCapInput_33");
            const d1=proof.named(p1,"mediaDeckDialCapInput_56");
            const d2=proof.named(p2,"mediaDeckDialCapInput_57");
            const shared=p1.capCustody;
            if (!a || !b || !long || !secondLong || !small || !d1 || !d2) return;
            proof.require(shared===p2.capCustody && Caps.inventoryValid(shared.state), "one exact shared custody");
            switch(proof.phase) {
            case 0:
                proof.require(p1.previewOctave===0 && p2.previewOctave===0,"initial octave");
                proof.click(a,Qt.MiddleButton); break;
            case 1:
                proof.require(shared.held?.id==="px1:27" && !p1.capAt(27)
                    && proof.named(a.parent,"mediaDeckExposedKeyswitch")?.visible
                    && p1.previewOctave===0,"middle lift exposed switch and did not execute OCT+");
                proof.click(b,Qt.LeftButton); break;
            case 2:
                proof.require(!shared.held && p2.capAt(32)?.id==="px1:27" && p1.capAt(27)?.id==="px2:32"
                    && p2.previewOctave===0,"cross keyboard placement moved exact portable functions without firing");
                proof.click(b,Qt.LeftButton); break;
            case 3:
                proof.require(p2.previewOctave===1 && p1.previewOctave===0,"OCT+ executes on receiving pad");
                pointer.mousePress(a,a.width/2,a.height/2,Qt.LeftButton,Qt.NoModifier,20); break;
            case 4:
                if (!proof.settled(p1.heldNote==="F3" && p1.previewOctave===0,"note function moved into former utility switch: held="+p1.heldNote+" cap="+JSON.stringify(p1.capAt(27))+" pressed="+a.pressed)) return;
                pointer.mouseRelease(a,a.width/2,a.height/2,Qt.LeftButton,Qt.NoModifier,20); break;
            case 5:
                if (!proof.settled(!p1.heldNote,"note preview released: pressed="+a.pressed+" receipt="+p1.heldNoteReceipt)) return;
                proof.click(long,Qt.MiddleButton); break;
            case 6:
                proof.require(shared.held?.id==="px1:32","two-cell cap lifted");
                proof.click(small,Qt.LeftButton); break;
            case 7:
                proof.require(shared.held?.id==="px1:32" && p2.capAt(33)?.id==="px2:33",
                    "two-cell part refused at one-cell pad: "+JSON.stringify(shared.held)+" cap="+JSON.stringify(p2.capAt(33)));
                proof.click(secondLong,Qt.LeftButton); break;
            case 8:
                if (!proof.settled(!shared.held && p1.capAt(33)?.id==="px1:32","same-fit long caps exchanged: "+JSON.stringify(shared.held)+" cap="+JSON.stringify(p1.capAt(33)))) return;
                proof.click(d1,Qt.MiddleButton); break;
            case 9:
                proof.require(shared.held?.id==="px1:56" && proof.named(d1.parent,"mediaDeckKeyboardExposedDialShaft")?.visible,
                    "rotary cap removed, real shaft visible");
                proof.click(b,Qt.LeftButton); break;
            case 10:
                proof.require(shared.held?.id==="px1:56","shaft cap refused on key");
                proof.click(d2,Qt.LeftButton); break;
            case 11:
                proof.require(!shared.held && p2.capAt(57)?.id==="px1:56" && p1.capAt(56)?.id==="px2:57",
                    "dial physical identity moved to compatible shaft");
                proof.click(b,Qt.MiddleButton); break;
            case 12:
                proof.require(shared.held?.id==="px1:27","hold displaced cap before reset");
                proof.click(l1,Qt.MiddleButton); break;
            case 13:
                proof.require(!shared.held && JSON.stringify(shared.state)===JSON.stringify(Caps.factoryInventory())
                    && p2.previewOctave===1 && !p1.sideLeverDown,"PX1 factory reset restored both and left settings alone");
                proof.click(l1,Qt.LeftButton); break;
            case 14:
                proof.require(p1.sideLeverDown,"original left lever action survives reset");
                proof.click(a,Qt.MiddleButton);break;
            case 15:
                proof.require(shared.held?.id==="px1:27","new hold");
                proof.click(l2,Qt.MiddleButton);break;
            case 16:
                proof.require(!shared.held && JSON.stringify(shared.state)===JSON.stringify(Caps.factoryInventory())
                    && p1.sideLeverDown && p2.previewOctave===1,"PX2 reset likewise restores both atomically");
                console.info("PX12_PORTABLE_FUNCTION_CAPS_NATIVE_PASS");
                stop();Qt.quit();return;
            }
            proof.phase++;
        } catch(error) {
            console.error("PX12_PORTABLE_FUNCTION_CAPS_NATIVE_FAIL",proof.phase,String(error));
            stop();Qt.exit(1);
        }
    }
}
