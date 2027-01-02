import QtQuick
import QtTest
import "../../components" as C
import "../../widgets" as W
Item {
    id:root
    width:640;height:280
    C.RepeatOperationLifecycle {id:life}
    property var original:null
    property int calls:0
    function admit(scope) {const exact=life.begin(scope);if(exact){original=exact;calls++}}
    C.ActionButton {
        id:action;x:10;y:10;width:210;height:35;repeatArtwork:true
        label:"REFRESH OWNER";repeatLifecycle:life;available:!life.busy
        onLeftClicked:admit("action")
    }
    C.ModeButton {
        id:mode;x:10;y:60;width:160;height:45;resetArtwork:true;labelText:"RESCAN"
        repeatLifecycle:life;interactive:!life.busy
        onTriggered:admit("mode")
    }
    W.TimeActionButton {
        id:time;x:10;y:120;width:180;height:35;resetArtwork:true;label:"RECHECK"
        repeatLifecycle:life;available:!life.busy
        onLeftClicked:admit("time")
    }
    C.ReloadButton {
        id:reload;x:220;y:60;repeatLifecycle:life;available:!life.busy
        onReloadRequested:admit("reload")
    }
    C.ResetButton {
        id:retryButton;x:10;y:170;width:180;height:35
        label:"RETRY SOURCE";repeatLifecycle:life;available:!life.busy
        onLeftClicked:admit("retry")
    }
    C.ActionButton {
        id:staticButton;x:220;y:120;width:180;height:35;repeatArtwork:true;label:"STATIC"
    }
    Rectangle {id:elsewhere;x:450;y:30;width:100;height:100;color:C.Colors.dark}
    TestCase {
        name:"RepeatOperationLifecycle";when:windowShown
        function glyph(button) {
            const name=button===reload?"managedReloadLoadingArtwork":"repeatLoadingOuroborosArtwork";
            return findChild(button,name);
        }
        function test_actualOwnerActions() {
            const active=[action,mode,time,reload,retryButton]
            tryVerify(()=>active.every(b=>!!glyph(b)))
            verify(!findChild(staticButton,"repeatLoadingOuroborosArtwork"))
            verify(findChild(staticButton,"resetOuroborosArtwork").visible)
            for (const b of active) {
                compare(glyph(b).phase,"idle");compare(glyph(b).filledTailCount,0)
                const callsBefore=calls
                mouseClick(b,b.width/2,b.height/2,Qt.LeftButton)
                compare(calls,callsBefore+1);compare(life.phase,"running")
                const ticket=original
                verify(life.busy);verify(!life.begin("second owner"))
                verify(!life.advance({},.8));verify(life.advance(ticket,.5))
                verify(!life.complete({}, "success"));verify(!life.complete(ticket,"pending"))
                tryVerify(()=>glyph(b).animationActive)
                compare(glyph(b).filledTailCount,3)
                mouseClick(b,b.width/2,b.height/2,Qt.LeftButton)
                compare(calls,callsBefore+1)
                mouseMove(elsewhere,10,10);wait(25)
                verify(life.complete(ticket,"failure"));verify(!life.busy)
                tryCompare(glyph(b),"rotationAngle",0);compare(glyph(b).filledTailCount,3)
                // A disabled MouseArea does not observe leave. Exercise a
                // new real entry/leave after the owner makes the button available.
                mouseMove(b,b.width/2,b.height/2);wait(25)
                mouseMove(root,390,230);tryCompare(b,"hovered",false)
                tryCompare(glyph(b),"activeInk",C.Colors.red)
                mouseMove(b,b.width/2,b.height/2);wait(25)
                verify(glyph(b).activeInk!==C.Colors.red)
                mousePress(b,b.width/2,b.height/2,Qt.LeftButton)
                compare(calls,callsBefore+1)
                mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton)
                compare(calls,callsBefore+2)
                const retry=original
                verify(retry!==ticket);compare(glyph(b).filledTailCount,0)
                verify(!life.complete(ticket,"success"));verify(life.complete(retry,"success"))
                compare(glyph(b).filledTailCount,6);tryCompare(glyph(b),"rotationAngle",0)
                verify(life.reset())
            }
        }
        function test_staleAndCancellation() {
            life.reset();const old=life.begin("old-output");
            verify(life.advance(old,.999));verify(life.invalidate(old))
            compare(glyph(action).filledTailCount,0);compare(life.phase,"cancelled")
            const next=life.begin("new-output")
            verify(!life.reset());verify(!life.invalidate(old));verify(!life.complete(old,"success"))
            compare(glyph(action).filledTailCount,0)
            action.visible=false;tryCompare(glyph(action),"rotationAngle",0)
            verify(!glyph(action).animationActive)
            action.visible=true;tryVerify(()=>glyph(action).animationActive)
            verify(life.complete(next,"failure"));compare(glyph(action).filledTailCount,0)
            life.reset()
        }
    }
}
