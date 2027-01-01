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
        mouth.outwardUp=false; mouth.seatExposureLimit=0;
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
    function test_admitted_cassette_requests_exact_return() {
        mouth.outwardUp=true;
        mouth.seatExposureLimit=64;
        mouth.packet=first;
        verify(mouth.seatedExposure>0);
        const x=mouth.x+mouth.width/2;
        const y=mouth.y+mouth.openingTop-Math.floor(mouth.seatedExposure/2);
        mouseClick(test,x,y,Qt.LeftButton);
        compare(inserts.count,0);
        mousePress(test,x,y,Qt.MiddleButton);
        mouseMove(test,x+18,y,20);
        mouseRelease(test,x+18,y,Qt.MiddleButton);
        compare(inserts.count,0);
        mousePress(test,x,y,Qt.MiddleButton);
        mouth.packet=second;
        mouseRelease(test,x,y,Qt.MiddleButton);
        compare(inserts.count,0);
        mouseClick(test,x,y,Qt.MiddleButton);
        compare(inserts.count,1);
        compare(inserts.signalArguments[0][0],second);
        compare(mouth.packet,second);
        compare(ejects.count,0);
        mouth.inserting=true;
        mouseClick(test,x,y,Qt.MiddleButton);
        mouseClick(test,x,y,Qt.RightButton);
        compare(inserts.count,1);
        compare(ejects.count,0);
        // Only the owner retires the packet after its actual receipt.
        mouth.packet=null;
        mouth.inserting=false;
        compare(mouth.seatedExposure,0);
        mouth.packet=first;
        verify(mouth.seatedExposure>0);
        mouseClick(test,x,y,Qt.MiddleButton);
        compare(inserts.count,2);
        compare(inserts.signalArguments[1][0],first);
        mouth.outwardUp=false;
        mouth.seatExposureLimit=0;
    }
    function test_returnable_disc_and_passive_file_face() {
        mouth.outwardUp=true;
        mouth.seatExposureLimit=64;
        const file=Object.freeze({kind:"shelf-file",name:"budget.txt",extension:"txt",diameter:120});
        const packet=Object.freeze({kind:"cd",media:file,diameter:120,label:"budget.txt",returnable:true});
        mouth.packet=packet;
        verify(mouth.seatedExposure>0);
        const face=findChild(mouth,"passiveCarrierFilenameInk");
        verify(face);
        compare(face.text,"budget.txt");
        const x=mouth.x+mouth.width/2;
        const y=mouth.y+mouth.openingTop-5;
        mouseClick(test,x,y,Qt.MiddleButton);
        compare(inserts.count,1);
        compare(inserts.signalArguments[0][0],packet);
        mouth.packet=Object.freeze({kind:"cd",media:file,diameter:120,label:"stock"});
        mouseClick(test,x,y,Qt.MiddleButton);
        compare(inserts.count,1);
        mouseClick(test,x,y,Qt.RightButton);
        compare(ejects.count,1);
        compare(ejects.signalArguments[0][0],mouth.packet);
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
