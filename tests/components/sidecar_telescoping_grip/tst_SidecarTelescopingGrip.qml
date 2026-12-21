import QtQuick
import QtTest
import "../../../widgets" as Widgets

Item {
    id: fixture
    width: 220; height: 200
    Widgets.SidecarTelescopingGrip {
        id: first
        moduleName: "First"
        x: 20
        y: 20 + travel
        travelLimit: 60
    }
    Widgets.SidecarTelescopingGrip {
        id: second
        moduleName: "Second"
        x: 50
        y: 20 + travel
        travelLimit: 40
    }
    TestCase {
        name: "SidecarTelescopingGrip"
        when: windowShown
        function test_deliberateMovementAndClamp() {
            mouseClick(first,8,6);
            compare(first.travel,0);
            mousePress(fixture,28,26);
            mouseMove(fixture,28,29,15,Qt.LeftButton);
            compare(first.travel,0);
            mouseMove(fixture,28,61,15,Qt.LeftButton);
            compare(first.travel,35);
            compare(first.requestedTravel,0);
            mouseMove(fixture,28,164,15,Qt.LeftButton);
            compare(first.travel,60);
            mouseRelease(fixture,28,164);
            compare(first.requestedTravel,60);
            compare(second.travel,0);
            compare(first.previewTravel,-1);

            // Changing screen or obstruction limits never re-saves the user
            // offset. Reducing then restoring room restores the same slide.
            first.travelLimit = 18;
            compare(first.travel,18);
            compare(first.requestedTravel,60);
            first.travelLimit = 60;
            compare(first.travel,60);

            mousePress(fixture,28,86);
            mouseMove(fixture,28,36,15,Qt.LeftButton);
            compare(first.travel,10);
            mouseRelease(fixture,28,36);
            compare(first.travel,10);
            first.forceActiveFocus();
            keyClick(Qt.Key_Home);
            compare(first.travel,0);
        }
    }
}
