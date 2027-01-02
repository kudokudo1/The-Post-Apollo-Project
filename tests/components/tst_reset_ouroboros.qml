import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as C
import "../../widgets/hub" as H
Item {
    id:root
    width:520;height:420
    Rectangle { anchors.fill:parent;color:C.Colors.dark }
    property int resetCount:0
    property int retryCount:0
    property string stopwatchAction:""
    C.ResetButton { id:compact;x:10;y:10;width:24;height:24;onLeftClicked:root.resetCount++ }
    C.ResetButton { id:normal;x:60;y:10;width:140;height:32;label:"RETRY READBACK";onLeftClicked:root.retryCount++ }
    C.ResetButton { id:unavailable;x:220;y:10;width:32;height:32;available:false;onLeftClicked:root.resetCount++ }
    C.ResetButton { id:narrow;x:270;y:10;width:44;height:26;label:"RESET" }
    C.ResetOuroborosArtwork { id:vector;x:10;y:90;width:96;height:96;ink:C.Colors.white }
    Image { id:canonical;x:130;y:90;width:96;height:96;source:"../../assets/icons/reset-ouroboros.svg";sourceSize:Qt.size(96,96) }
    H.ApolloHubStopwatchControls {
        id:stopwatch;x:250;y:90;width:245;height:180
        stopwatchSnapshot:({source:"timew-monotonic-stopwatch",elapsed:"00:01:02.34",running:false,started:true,lapCount:0,lapLimit:10,recentLaps:[]})
        onActionRequested:action=>root.stopwatchAction=action
    }
    Rectangle { id:neutral;x:450;y:270;width:40;height:35;color:C.Colors.dark }
    TestCase {
        name:"ResetOuroboros";when:windowShown
        function test_display_and_actions() {
            mouseMove(neutral,10,10);wait(50)
            const art=findChild(compact,"resetOuroborosArtwork")
            verify(art&&art.width<=compact.width&&art.height<=compact.height)
            verify(!findChild(compact,"resetRenderedCaption").visible)
            verify(!findChild(narrow,"resetRenderedCaption").visible)
            const caption=findChild(normal,"resetRenderedCaption")
            verify(caption.visible);compare(caption.text,"RETRY READBACK")
            compare(art.ink,compact.foregroundColor)
            mouseMove(compact,12,12);wait(50)
            verify(compact.hovered);compare(art.ink,compact.foregroundColor)
            mousePress(compact,12,12,Qt.LeftButton);wait(30)
            verify(compact.pressed);compare(art.ink,C.Colors.black);compare(root.resetCount,0)
            mouseRelease(compact,12,12,Qt.LeftButton);compare(root.resetCount,1)
            mouseClick(normal,70,16,Qt.LeftButton);compare(root.retryCount,1)
            mouseClick(unavailable,16,16,Qt.LeftButton);compare(root.resetCount,1)
            mouseMove(neutral,10,10)
        }
        function test_real_hub_stopwatch_reset() {
            const art=findChild(stopwatch,"resetOuroborosArtwork")
            verify(art)
            let button=art
            while(button && button.label!=="RESET STOPWATCH")button=button.parent
            verify(button&&button.available)
            mouseClick(button,button.width/2,button.height/2,Qt.LeftButton)
            compare(root.stopwatchAction,"reset")
            root.stopwatchAction=""
            stopwatch.stopwatchSnapshot=({source:"timew-monotonic-stopwatch",elapsed:"00:01:02.34",running:true,started:true,lapCount:0,lapLimit:10,recentLaps:[]})
            verify(!button.available)
            mouseClick(button,button.width/2,button.height/2,Qt.LeftButton)
            compare(root.stopwatchAction,"")
        }
        function test_vector_matches_svg() {
            tryCompare(canonical,"status",Image.Ready)
            wait(80)
            // QtTest grabImage() crops item origins in logical coordinates
            // from the device-pixel window image. Sample the root at the
            // native DPR instead to avoid that fractional-scale crop bug.
            const raster=grabImage(root),scale=root.Screen.devicePixelRatio
            const extent=Math.floor(96*scale)
            let total=0,mismatches=0,vectorInk=0,assetInk=0
            for(let yy=0;yy<extent;yy++)for(let xx=0;xx<extent;xx++){
                const v=raster.red(Math.round(10*scale)+xx,Math.round(90*scale)+yy)>125
                const a=raster.red(Math.round(130*scale)+xx,Math.round(90*scale)+yy)>125
                vectorInk+=v?1:0;assetInk+=a?1:0
                total++;mismatches+=v!==a?1:0
            }
            verify(vectorInk>1000&&assetInk>1000,"Native artwork and SVG must both actually render")
            verify(mismatches/total<.035,"native vs exact approved SVG mismatch count "+mismatches)
        }
    }
}
