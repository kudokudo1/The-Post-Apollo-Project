import QtQuick
import QtTest
import "../../components" as C
import "../../widgets" as W
Item {
    id: root
    width: 460; height: 180
    Rectangle {anchors.fill:parent;color:"#301c3a"}
    property int count:0
    C.CancelButton{id:square;x:10;y:10;width:34;height:32;onTriggered:root.count++}
    C.CancelButton{id:wide;x:70;y:10;width:180;height:32;label:"CANCEL EXPORT";onTriggered:root.count++}
    C.CancelButton{id:disabled;x:270;y:10;width:34;height:32;available:false;onTriggered:root.count++}
    W.SoulCancelButton{id:picker;x:10;y:70;width:160;height:28;cancelActive:false;label:"PICK";onTriggered:root.count++}
    Rectangle{id:neutral;x:400;y:120;width:40;height:40;color:"transparent"}
    TestCase {
        name:"UniversalCancel";when:windowShown
        function test_geometry_and_pointer(){
            mouseMove(neutral,10,10);wait(80)
            verify(!findChild(square,"cancelRenderedCaption").visible)
            verify(findChild(wide,"cancelRenderedCaption").visible)
            compare(findChild(wide,"cancelRenderedCaption").text,"EXPORT")
            wide.label="CANCEL"; verify(!findChild(wide,"cancelRenderedCaption").visible)
            wide.label="CANCEL EXPORT"; verify(findChild(wide,"cancelRenderedCaption").visible)
            const art=findChild(square,"cancelStopArtwork")
            compare(art.symbol,"stop");compare(art.stopColor,C.Colors.red)
            compare(square.activeBorderColor,C.Colors.red)
            const hash=findChild(square,"cancelStopArtworkHash")
            const legacy=findChild(square,"buttonSampledArtworkGlow")
            verify(hash&&legacy)
            compare(hash.safeSource,art);compare(legacy.safeSource,null)
            const rect=Qt.rect(art.x,art.y,art.width,art.height)
            compare(Qt.rect(hash.x,hash.y,hash.width,hash.height),rect)
            square.width=52; wait(30)
            compare(Qt.rect(hash.x,hash.y,hash.width,hash.height),Qt.rect(art.x,art.y,art.width,art.height))
            compare(legacy.safeSource,null)
            square.width=34;wait(30)
            compare(square.fillColor,C.Colors.black)
            compare(square.destructive,false)
            const image=grabImage(root),p=art.mapToItem(root,0,0)
            let red=0,white=0
            for(let y=Math.ceil(p.y);y<Math.floor(p.y+art.height);y++)for(let x=Math.ceil(p.x);x<Math.floor(p.x+art.width);x++){
                const r=image.red(x,y),g=image.green(x,y),b=image.blue(x,y)
                if(r>g*1.6&&r>b*1.6&&r>100)red++
                if(Math.min(r,g,b)>160)white++
            }
            verify(red>10&&white>10,"actual red inset and white stop face")
            mouseMove(square,17,16);wait(80)
            compare(square.fillColor,C.Colors.yellow)
            compare(square.activeBorderColor,C.Colors.red)
            mousePress(square,17,16,Qt.LeftButton);wait(80)
            compare(square.pressed,true);compare(root.count,0)
            mouseRelease(square,17,16,Qt.LeftButton);compare(root.count,1)
            mouseClick(wide,wide.width/2,wide.height/2);compare(root.count,2)
            mouseClick(disabled,17,16);compare(root.count,2)
        }
        function test_picker_compatibility(){
            verify(!findChild(picker,"cancelStopArtwork").visible)
            compare(picker.showLabel,true)
            verify(findChild(picker,"buttonSampledArtworkGlow").safeSource!==null)
            picker.cancelActive=true;picker.label="CANCEL PICK";wait(50)
            verify(findChild(picker,"cancelStopArtwork").visible)
            compare(picker.accentColor,C.Colors.red)
            mouseClick(picker,picker.width/2,picker.height/2);compare(root.count,3)
        }
    }
}
