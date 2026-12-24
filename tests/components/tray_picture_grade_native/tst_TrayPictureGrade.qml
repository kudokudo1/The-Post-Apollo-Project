import QtQuick
import QtTest
import "../../../widgets"
Item {
    width: 140; height: 120
    property vector3d grade: Qt.vector3d(0,0,0)
    property bool bypass: false
    property bool tapped: false
    Rectangle { anchors.fill: parent; color: "black" }
    Item {
        id: picture
        x: 10; y: 10; width: 100; height: 100
        layer.enabled: !bypass && (grade.x !== 0 || grade.y !== 0 || grade.z !== 0)
        layer.effect: MediaDeckPictureGradeEffect { grade: testRoot.grade }
        Rectangle { anchors.fill: parent; color: "#cc4020" }
        MouseArea { anchors.fill: parent; onClicked: testRoot.tapped = true }
    }
    id: testRoot
    Rectangle { x: 115; y: 10; width: 20; height: 100; color: "cyan" }
    TestCase {
        name: "TrayPictureGrade"
        when: windowShown
        function sample() { waitForRendering(picture); wait(40); return grabImage(testRoot).pixel(30,30); }
        function test_grade() {
            verify(GraphicsInfo.api !== GraphicsInfo.Software,"Requires shader backend");
            const baseline=sample(); compare(baseline,"#cc4020");
            testRoot.grade=Qt.vector3d(50,0,0); const hue=sample(); verify(hue !== baseline);
            testRoot.grade=Qt.vector3d(0,-100,0); const grey=sample();
            verify(Math.abs(grey.r-grey.g)<.015 && Math.abs(grey.g-grey.b)<.015,grey);
            testRoot.grade=Qt.vector3d(0,0,40); const bright=sample(); verify(bright.g > baseline.g+.1);
            compare(grabImage(testRoot).pixel(125,30),"#00ffff");
            mouseClick(picture,40,40); verify(testRoot.tapped,"graded content remains interactive");
            testRoot.bypass=true; compare(sample(),baseline);
            testRoot.bypass=false; verify(sample().g > baseline.g+.1);
            testRoot.grade=Qt.vector3d(0,0,0); compare(sample(),baseline);
        }
    }
}
