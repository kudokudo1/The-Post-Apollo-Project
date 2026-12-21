import QtQuick
import QtTest
import "../../../widgets"
import "../../../components/MediaCassettePhysical.js" as Physical

TestCase {
    id: test
    name: "OpticalCartridgeMouth"
    when: windowShown
    visible: true
    width: 450
    height: 440
    readonly property var first: Object.freeze({kind:"tape", label:"FIRST", media:Physical.issue("/opt/demo-first",.65)})
    readonly property var second: Object.freeze({kind:"tape", label:"SECOND", media:Physical.issue("/opt/demo-second",.65)})
    MediaDeckOpticalSourceCartridge {
        id: mouth
        x: 80
        y: 200
        width: 240
    }
    SignalSpy { id: inserts; target:mouth; signalName:"insertRequested" }
    SignalSpy { id: ejects; target:mouth; signalName:"ejectRequested" }
    SignalSpy { id: cycles; target:mouth; signalName:"cycleRequested" }
    function init() {
        mouth.packet=null; mouth.stagedPacket=null; mouth.cycleAvailable=false; mouth.inserting=false;
        inserts.clear(); ejects.clear(); cycles.clear();
    }
    function test_staged_gesture_targets_exact_receipt() {
        mouth.packet=first;
        mouth.stagedPacket=second;
        verify(mouth.stagedHeight>30);
        mouseClick(test,200,225,Qt.LeftButton);
        compare(inserts.count,0);
        compare(ejects.count,0);
        mouseClick(test,200,225,Qt.MiddleButton);
        compare(inserts.count,1);
        compare(inserts.signalArguments[0][0],second);
        mouseClick(test,200,225,Qt.RightButton);
        compare(ejects.count,1);
        compare(ejects.signalArguments[0][0],second);
        mouth.inserting=true;
        mouseClick(test,200,225,Qt.RightButton);
        compare(ejects.count,1);
    }
    function test_loaded_choice_and_exact_press() {
        mouth.packet=first;
        mouth.cycleAvailable=true;
        mouseClick(test,200,204,Qt.LeftButton);
        compare(cycles.count,1);
        compare(cycles.signalArguments[0][0],first);
        mousePress(test,200,204,Qt.RightButton);
        mouth.packet=second;
        mouseRelease(test,200,204,Qt.RightButton);
        compare(ejects.count,0);
        mouseClick(test,200,204,Qt.RightButton);
        compare(ejects.signalArguments[0][0],second);
    }
    function test_shelf_keeps_right_click() {
        mouth.outwardUp=true;
        mouth.packet=first;
        mouseClick(test,200,204,Qt.MiddleButton);
        compare(inserts.count,0);
        mouseClick(test,200,204,Qt.RightButton);
        compare(ejects.signalArguments[0][0],first);
        mouth.outwardUp=false;
    }
}
