import QtQuick
import QtTest
import "../../components" as C
import "../../widgets/cpuplus" as Cpu
Item {
 id: root; width:480;height:400
 property int cancelCount:0
 property int applyCount:0
 Cpu.TabletCalibrationSurface {
    width:root.width;height:root.height
    baselineMatrix:[1,0,0,0,1,0];targetOutput:"SYNTHETIC"
    onCancelRequested:root.cancelCount++
    onAcceptRequested:root.applyCount++
 }
 TestCase{
    name:"ActualSpecializedCancel";when:windowShown
    function test_tablet_cancel(){
        const cancel=findChild(root,"tabletCalibrationCancel")
        verify(cancel);verify(findChild(cancel,"cancelStopArtwork"))
        compare(cancel.activeBorderColor,C.Colors.red);compare(cancel.destructive,false)
        mousePress(cancel,cancel.width/2,cancel.height/2,Qt.LeftButton)
        compare(root.cancelCount,0);compare(root.applyCount,0)
        mouseRelease(cancel,cancel.width/2,cancel.height/2,Qt.LeftButton)
        compare(root.cancelCount,1);compare(root.applyCount,0)
    }
 }
}
