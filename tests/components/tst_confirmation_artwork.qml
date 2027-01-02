import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as C
Item {
    id: root
    width:900;height:900
    Rectangle {anchors.fill:parent;color:C.Colors.dark}
    property int clicks:0
    C.ConfirmModeButton {id:compact;x:10;y:10;width:26;height:20;labelText:"OK";bordered:true;onTriggered:root.clicks++}
    C.ConfirmModeButton {id:wide;x:60;y:10;width:96;height:28;labelText:"CONFIRM";bordered:true;onTriggered:root.clicks++}
    C.ConfirmModeButton {id:guarded;x:180;y:10;width:36;height:36;interactive:false;onTriggered:root.clicks++}
    C.ConfirmModeButton {id:disabled;x:240;y:10;width:36;height:36;enabled:false;onTriggered:root.clicks++}
    Rectangle {id:neutral;x:560;y:390;width:30;height:20;color:C.Colors.dark}
    Repeater {
        model:[16,24,32,128]
        Item {
            required property int index
            required property int modelData
            x:20;y:72+index*65
            C.ConfirmationArtwork {objectName:"native_"+modelData;x:0;y:0;width:modelData;height:modelData;ink:C.Colors.white}
            Image {objectName:"svg_"+modelData;x:200;y:0;width:modelData;height:modelData;source:"../../assets/icons/confirm-star-cuff.svg";
                sourceSize:Qt.size(Math.round(modelData*root.Screen.devicePixelRatio),Math.round(modelData*root.Screen.devicePixelRatio))}
        }
    }
    TestCase {
        name:"ConfirmationArtwork";when:windowShown
        function test_state_and_guard(){
            mouseMove(neutral,10,10);wait(80)
            const glyph=findChild(compact,"confirmationStarCuffArtwork")
            verify(glyph);compare(glyph.width,16);compare(glyph.ink,C.Colors.white)
            verify(!findChild(compact,"confirmationRenderedCaption").visible)
            const caption=findChild(wide,"confirmationRenderedCaption")
            verify(caption.visible);compare(caption.text,"CONFIRM")
            mouseMove(compact,13,10);wait(30);compare(glyph.ink,C.Colors.orange)
            mousePress(compact,13,10,Qt.LeftButton);compare(glyph.ink,C.Colors.black);compare(root.clicks,0)
            mouseRelease(compact,13,10,Qt.LeftButton);compare(root.clicks,1)
            mouseMove(neutral,10,10);compact.selected=true;wait(20);compare(glyph.ink,C.Colors.green)
            compact.selected=false
            mouseClick(guarded,18,18,Qt.LeftButton);mouseClick(disabled,18,18,Qt.LeftButton)
            compare(root.clicks,1)
            verify(findChild(guarded,"confirmationStarCuffArtwork").opacity<.5)
            verify(findChild(disabled,"confirmationStarCuffArtwork").opacity<.5)
            mouseClick(wide,48,14,Qt.LeftButton);compare(root.clicks,2)
        }
        function test_vector_matches_asset(){
            for(const size of [16,24,32,128])tryCompare(findChild(root,"svg_"+size),"status",Image.Ready)
            wait(100)
            const raster=grabImage(root),scale=root.Screen.devicePixelRatio
            for(const [index,size] of [16,24,32,128].entries()){
                const extent=Math.floor(size*scale), y0=Math.round((72+index*65)*scale)
                let total=0,mismatch=0,vectorInk=0,assetInk=0
                for(let yy=0;yy<extent;yy++)for(let xx=0;xx<extent;xx++){
                    const v=raster.red(Math.round(20*scale)+xx,y0+yy)>125
                    const a=raster.red(Math.round(220*scale)+xx,y0+yy)>125
                    vectorInk+=v?1:0;assetInk+=a?1:0;total++;mismatch+=v!==a?1:0
                }
                verify(vectorInk>0 && assetInk>0,"each native and SVG glyph must render")
                console.info("CONFIRM_NATIVE_ASSET",size,scale,vectorInk,assetInk,mismatch,total)
                verify(mismatch/total<.10,"vector vs asset raster mismatch "+size+" "+mismatch)
            }
        }
    }
}
