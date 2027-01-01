import QtQuick
import QtTest
import "../../components" as C
Item {
 id:root;width:680;height:420
 property int moves:0
 property var request:null
 property var pose:({output:"SYNTHETIC",outputX:0,outputY:0,screenWidth:1920,screenHeight:1080,
                     areaX:20,areaY:40,areaWidth:1880,areaHeight:1000,width:480,height:340,left:200,bottom:200})
 Rectangle{anchors.fill:parent;color:"#201829"}
 C.TesseractPositionField{
  id:field;x:8;y:8;width:320;snapshot:root.pose;available:true
  onMoveRequested:(original,x,y)=>{
    root.moves++;root.request={original:original,x:x,y:y};
    root.pose=Object.assign({},root.pose,{left:x,bottom:root.pose.screenHeight-y-root.pose.height});
  }
 }
 TestCase{
    name:"PositionField";when:windowShown
    function test_pointer_and_actual_readback(){
        const display=findChild(field,"tesseractPositionDisplay"),mouse=findChild(field,"tesseractPositionPointer"),foot=findChild(field,"tesseractWidgetFootprint")
        verify(display.scaleFactor>0);compare(field.observed.x,200);compare(field.observed.y,540)
        verify(Math.abs(foot.width-480*display.scaleFactor)<.001)
        verify(Math.abs(foot.height-340*display.scaleFactor)<.001)
        const start=Qt.point(foot.x+foot.width/2,foot.y+foot.height/2)
        mousePress(mouse,start.x,start.y,Qt.LeftButton)
        mouseMove(mouse,display.width-2,2,20,Qt.LeftButton)
        verify(field.dragging);compare(root.moves,0)
        compare(field.candidate.x,1420);compare(field.candidate.y,40)
        mouseRelease(mouse,display.width-2,2,Qt.LeftButton)
        compare(root.moves,1);compare(root.request.x,1420);compare(root.request.y,40)
        compare(field.observed.x,1420);compare(field.observed.y,40)
        verify(!field.dragging)
        mouseClick(mouse,display.width*.45,display.height*.65)
        compare(root.moves,2);verify(root.request.x!==1420&&root.request.y!==40)
        field.forceActiveFocus();keyClick(Qt.Key_Left,Qt.ShiftModifier)
        compare(root.moves,3)
        field.available=false;mouseClick(mouse,5,5);compare(root.moves,3)
        field.available=true;mousePress(mouse,10,10)
        root.pose=Object.assign({},root.pose,{output:"CHANGED"})
        verify(!field.dragging);mouseRelease(mouse,100,100);compare(root.moves,3)
        field.width=580;wait(30)
        verify(display.width<=field.width&&display.height<=field.height)
    }
 }
}
