import QtQuick
import QtTest
import "../../../widgets"
import "../../../components"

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
        material: ({base:"#211b29",edge:"#584363",highlight:"#907b9d",recess:"#0b0610"})
    }

    TestCase {
        name: "MediaDeckTapeB"
        when: windowShown

        function clickAction(name) {
            const control = findChild(tapeB,"mediaDeckTapeBAction-" + name);
            verify(control);
            if (name === "EJECT") tryVerify(() => control.x > 0);
            else wait(40);
            mouseClick(control,control.width / 2,control.height / 2);
        }
        function test_independent_seat_and_eject() {
            verify(tapeA.engaged);
            verify(!tapeB.seated);
            verify(!tapeB.seatFolder("/tmp/B"));
            clickAction("OPEN");
            verify(tapeB.bay.lidOpen);
            verify(!tapeB.seatFolder("relative"));
            verify(tapeB.seatFolder("/tmp/B"));
            compare(tapeB.folder, "/tmp/B");
            compare(tapeB.bay.media.identity, "/tmp/B");
            verify(!tapeB.bay.playbackActive);
            tryCompare(tapeB.bay, "lidClosed", true);
            verify(tapeA.engaged);
            verify(!tapeB.eject());
            tapeB.visible = false;
            tapeB.visible = true;
            compare(tapeB.folder, "/tmp/B");
            clickAction("OPEN");
            clickAction("EJECT");
            verify(!tapeB.bay.loaded);
            compare(tapeA.media.identity, "tape-a");
            verify(tapeA.engaged);
        }
    }
}
