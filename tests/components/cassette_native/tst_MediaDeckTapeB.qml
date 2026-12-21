import QtQuick
import QtTest
import "../../../widgets"
import "../../../components"
import "../../../components/MediaCassettePhysical.js" as Physical

Item {
    width: 560
    height: 200

    MediaCassetteBay {
        id: tapeA
        x: 4
        y: 18
        width: 268
        height: 162
        rearEdgeY: 0
        media: ({identity: "tape-a", title: "Library tape", playing: true})
    }

    MediaDeckTapeB {
        id: tapeB
        objectName: "testTapeB"
        x: 286
        y: 20
        width: 268
        height: 160
        flatPaneWidth: width
        rearEdgeY: 0
        onEjectPhysicalCassette: exact => releasePhysicalCassette(exact)
        material: ({base:"#211b29",edge:"#584363",highlight:"#907b9d",recess:"#0b0610"})
    }

    TestCase {
        name: "MediaDeckTapeB"
        when: windowShown

        function test_independent_physical_seat_and_eject() {
            verify(tapeA.engaged);
            const exact = Physical.issue("/tmp/B",tapeB.bay.fitScale);
            const latch = findChild(tapeB,"mediaCassetteLidLatch");
            const face = findChild(tapeB,"mediaCassetteFaceEject");
            const lid = findChild(tapeB,"mediaCassetteClosedEject");
            verify(!tapeB.seatPhysicalCassette(exact));
            mouseClick(latch,latch.width/2,latch.height/2);
            verify(tapeB.bay.lidOpen);
            tryVerify(() => tapeB.bay.lidAngle >= 105);
            verify(tapeB.seatPhysicalCassette(exact));
            compare(tapeB.bay.physicalCassette,exact);
            verify(tapeB.bay.lidOpen);
            verify(!tapeB.bay.playbackActive);
            mouseClick(face,face.width/2,face.height/2,Qt.RightButton);
            verify(!tapeB.seated);
            verify(tapeB.bay.lidOpen);
            verify(tapeB.seatPhysicalCassette(exact));
            mouseClick(latch,latch.width/2,latch.height/2);
            tryCompare(tapeB.bay,"lidClosed",true);
            mouseClick(lid,lid.width/2,lid.height/2,Qt.RightButton);
            verify(!tapeB.seated);
            verify(tapeA.engaged);
        }
    }
}
