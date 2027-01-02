import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as C

Item {
    id: root
    width: 490; height: 300
    Rectangle { anchors.fill:parent; color:C.Colors.dark }
    property int calls: 0
    C.LoadingOuroboros { id: art; x:10;y:10;width:96;height:96 }
    Image { id: reference; x:130;y:10;width:96;height:96;source:"../../assets/icons/loading-ouroboros.svg";sourceSize:Qt.size(96,96) }
    C.LoadingActionButton { id: control;x:10;y:130;width:200;height:34;label:"REFRESH OUTPUT SAMPLE";onLeftClicked:root.calls++ }
    C.LoadingActionButton { id: compact;x:220;y:130;width:28;height:28;label:"LOAD";compactIconOnly:true }
    Rectangle { id: elsewhere;x:400;y:200;width:60;height:60;color:C.Colors.dark }
    TestCase {
        name:"LoadingOuroboros";when:windowShown
        function test_exact_idle_raster() {
            tryCompare(reference,"status",Image.Ready)
            wait(80)
            const raster=grabImage(root), scale=root.Screen.devicePixelRatio
            const n=Math.floor(96*scale)
            let total=0, mismatch=0, a=0,b=0
            for(let y=0;y<n;y++)for(let x=0;x<n;x++){
                const an=raster.green(Math.round(10*scale)+x,Math.round(10*scale)+y)>100
                const bn=raster.green(Math.round(130*scale)+x,Math.round(10*scale)+y)>100
                a+=an; b+=bn; mismatch+=an!==bn; total++
            }
            verify(a>800&&b>800,"Both artwork and canonical SVG are actually rendered")
            verify(mismatch/total<.035,"Idle native versus approved SVG mismatch "+mismatch/total)
        }
        function test_lifecycle() {
            compare(art.filledTailCount,0);compare(art.rotationAngle,0);verify(!art.animationActive)
            art.phase="running"; art.progress=-1
            tryVerify(()=>art.rotationAngle>10);compare(art.filledTailCount,0)
            art.progress=.5; compare(art.filledTailCount,3)
            art.progress=1; compare(art.filledTailCount,5)
            art.progress=NaN;compare(art.filledTailCount,0)
            art.progress=.5; art.visible=false
            tryCompare(art,"rotationAngle",0);verify(!art.animationActive)
            art.visible=true;tryVerify(()=>art.rotationAngle>10)
            art.reducedMotion=true;tryCompare(art,"rotationAngle",0);compare(art.filledTailCount,3)
            art.reducedMotion=false;tryVerify(()=>art.rotationAngle>10)
            art.phase="success";tryCompare(art,"rotationAngle",0);compare(art.filledTailCount,6);verify(!art.animationActive)
            art.progress=0;art.phase="running";compare(art.filledTailCount,0)
            art.progress=.5;compare(art.filledTailCount,3)
            art.phase="failure";tryCompare(art,"rotationAngle",0);compare(art.filledTailCount,3);compare(art.activeInk,C.Colors.red)
            art.progress=-1;compare(art.filledTailCount,3) // frozen, even if owner clears working field
            art.phase="running";compare(art.filledTailCount,0);tryVerify(()=>art.rotationAngle>10)
            art.phase="failure";compare(art.filledTailCount,0);verify(!art.animationActive)
            art.progress=0;art.phase="running";art.progress=1;art.phase="failure";compare(art.filledTailCount,5)
            art.progress=0;art.phase="running";art.progress=.5;art.phase="cancelled";compare(art.filledTailCount,0);verify(!art.animationActive)
            compare(art.activeInk,C.Colors.cyan)
            art.phase="idle";art.progress=-1
        }
        function test_button_style_and_pointer() {
            mouseMove(elsewhere,20,20);wait(40)
            const glyph=findChild(control,"loadingOuroborosArtwork")
            verify(glyph && findChild(control,"loadingRenderedCaption").visible);compare(glyph.ink,control.foregroundColor)
            verify(!findChild(compact,"loadingRenderedCaption").visible)
            mouseMove(control,100,17);wait(50)
            verify(control.hovered);compare(glyph.ink,C.Colors.orange)
            mousePress(control,100,17,Qt.LeftButton);wait(30)
            verify(control.pressed);compare(glyph.ink,C.Colors.black);compare(root.calls,0)
            mouseRelease(control,100,17,Qt.LeftButton);compare(root.calls,1)
            control.loadingProgress=.5;control.loadingPhase="running"
            control.loadingPhase="failure";compare(glyph.filledTailCount,3)
            mouseMove(elsewhere,20,20);compare(glyph.activeInk,C.Colors.red)
            mouseMove(control,100,17);wait(30);compare(glyph.activeInk,C.Colors.orange)
            mousePress(control,100,17,Qt.LeftButton);verify(control.pressed);compare(glyph.activeInk,C.Colors.black);compare(root.calls,1)
            mouseRelease(control,100,17,Qt.LeftButton);compare(root.calls,2)
            // Same owner admits the next request, only then reset progress.
            control.loadingProgress=-1;control.loadingPhase="running";compare(glyph.filledTailCount,0)
            control.available=false
            mouseClick(control,100,17,Qt.LeftButton);compare(root.calls,2)
            verify(glyph.animationActive)
            control.visible=false;tryCompare(glyph,"rotationAngle",0)
        }
    }
}
