import QtQuick
import QtTest
import "../../components" as C

Item {
    id:root;width:560;height:300
    property int reloads:0
    property int actions:0
    Rectangle {anchors.fill:parent;color:C.Colors.dark}
    C.ReloadButton {id:reload;x:10;y:10;onReloadRequested:root.reloads++}
    C.ReloadButton {id:legacy;x:70;y:10;rerunArtworkEnabled:false}
    C.ReloadButton {id:loading;x:130;y:10;loadingArtworkEnabled:true;loadingPhase:"running";loadingProgress:.4}
    C.ActionButton {id:repeat;x:10;y:80;width:140;height:30;label:"REFRESH STORED";repeatArtwork:true;onLeftClicked:root.actions++}
    C.ActionButton {id:compact;x:170;y:80;width:47;height:20;label:"RELOAD";repeatArtwork:true}
    C.ActionButton {id:undo;x:230;y:80;width:80;height:30;label:"UNDO"}
    TestCase {
        name:"RerunOuroboros";when:windowShown
        function test_genuine_static_reload_and_owner_loading(){
            const art=findChild(reload,"resetOuroborosArtwork")
            verify(art && !reload.showLabel && reload.contentGlowSource===art)
            compare(art.ink,reload.foregroundColor);compare(reload.width,35);compare(reload.height,32)
            const glow=findChild(reload,"buttonSampledArtworkGlow")
            verify(glow.sourceAttached&&glow.trackedCustomOrigin!==null)
            mouseMove(reload,17,16);compare(art.ink,reload.foregroundColor)
            mousePress(reload,17,16,Qt.LeftButton);compare(art.ink,C.Colors.black);compare(root.reloads,0)
            mouseRelease(reload,17,16,Qt.LeftButton);compare(root.reloads,1)
            reload.available=false;mouseClick(reload,17,16,Qt.LeftButton);compare(root.reloads,1)
            verify(!findChild(legacy,"resetOuroborosArtwork")&&legacy.showLabel)
            const observed=findChild(loading,"managedReloadLoadingArtwork")
            verify(observed&&observed.animationActive&&observed.filledTailCount===2)
            verify(!findChild(loading,"resetOuroborosArtwork"))
            loading.loadingPhase="failure";compare(observed.filledTailCount,2);verify(!observed.animationActive)
        }
        function test_explicit_repeat_keeps_exact_guard_and_caption(){
            const art=findChild(repeat,"resetOuroborosArtwork")
            const caption=findChild(repeat,"resetRenderedCaption")
            verify(art&&caption&&caption.visible);compare(caption.text,"REFRESH STORED")
            verify(!repeat.showLabel&&repeat.contentGlowSource===art.parent)
            const glow=findChild(repeat,"buttonSampledArtworkGlow")
            verify(glow.sourceAttached&&glow.trackedCustomOrigin!==null)
            mouseClick(repeat,70,15,Qt.LeftButton);compare(root.actions,1)
            repeat.available=false;mouseClick(repeat,70,15,Qt.LeftButton);compare(root.actions,1)
            verify(findChild(compact,"resetOuroborosArtwork")&&!findChild(compact,"resetRenderedCaption").visible)
            verify(undo.showLabel&&!findChild(undo,"resetOuroborosArtwork"))
        }
    }
}
