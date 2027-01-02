import QtQuick
import QtTest
import "../../components" as C
import "../../widgets" as W

Item {
    id:root;width:640;height:350
    Rectangle{anchors.fill:parent;color:C.Colors.dark}
    property int actionCalls:0
    property int resetCalls:0
    property int reloadCalls:0
    property int modeCalls:0
    property int menuCalls:0
    property int timeCalls:0
    property int reducedCalls:0
    property int asyncCalls:0
    C.ActionButton{id:action;x:15;y:15;width:125;height:35;repeatArtwork:true;label:"RESET";onLeftClicked:root.actionCalls++}
    C.ResetButton{id:reset;x:155;y:15;width:40;height:35;onLeftClicked:root.resetCalls++}
    C.ReloadButton{id:reload;x:210;y:15;onReloadRequested:root.reloadCalls++}
    C.ModeButton{id:mode;x:265;y:15;width:100;height:35;textOnly:true;resetArtwork:true;labelText:"RETRY";onTriggered:root.modeCalls++}
    W.SoulMenuCommandRow{id:menu;x:15;y:65;width:230;height:28;resetArtwork:true;labelText:"Reset Display";onTriggered:root.menuCalls++}
    W.TimeActionButton{id:time;x:260;y:65;width:110;height:35;resetArtwork:true;label:"RESET";onLeftClicked:root.timeCalls++}
    C.ActionButton{id:reduced;x:15;y:115;width:110;height:35;repeatArtwork:true;label:"REDUCED";property bool reducedMotion:true;onLeftClicked:root.reducedCalls++}
    C.RepeatOperationLifecycle{id:life}
    C.ActionButton{id:async;x:150;y:115;width:130;height:35;repeatArtwork:true;label:"READ";repeatLifecycle:life;available:!life.busy
        onLeftClicked:{const exact=life.begin("fixture");if(exact)root.asyncCalls++}
    }
    Rectangle{id:neutral;x:450;y:250;width:120;height:50;color:C.Colors.dark}
    SignalSpy{id:turns;signalName:"revolutionFinished"}
    TestCase {
        name:"StaticOuroborosTurn";when:windowShown
        function art(b){return findChild(b,"resetOuroborosArtwork")}
        function waitTurn(g,n){tryCompare(turns,"count",n,1500);tryCompare(g,"animationActive",false,1200);compare(g.rotationAngle,0)}
        function test_shared_pointer_once_each() {
            const cases=[[action,"actionCalls"],[reset,"resetCalls"],[reload,"reloadCalls"],[mode,"modeCalls"],[menu,"menuCalls"],[time,"timeCalls"]];
            for(const entry of cases){
                const b=entry[0],g=art(b);verify(g);
                turns.target=g;turns.clear();
                const prior=root[entry[1]];
                mouseMove(b,b.width/2,b.height/2);wait(45);
                compare(g.rotationAngle,0);verify(!g.animationActive);compare(turns.count,0)
                mousePress(b,b.width/2,b.height/2,Qt.LeftButton);wait(45);
                verify(!g.animationActive);compare(root[entry[1]],prior)
                mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton);
                compare(root[entry[1]],prior+1);tryVerify(()=>g.animationActive)
                tryVerify(()=>g.rotationAngle>0&&g.rotationAngle<360)
                waitTurn(g,1);mouseMove(neutral,15,15)
            }
        }
        function test_repeated_clicks_exact_turns_and_disabled() {
            const g=art(action);turns.target=g;turns.clear();
            const prior=root.actionCalls;
            mouseClick(action,60,17,Qt.LeftButton)
            mouseClick(action,60,17,Qt.LeftButton)
            compare(root.actionCalls,prior+2);tryVerify(()=>g.animationActive)
            waitTurn(g,2);
            mouseClick(action,60,17,Qt.RightButton);wait(80);compare(turns.count,2);compare(root.actionCalls,prior+2)
            action.available=false;mouseClick(action,60,17,Qt.LeftButton);wait(80);compare(turns.count,2);verify(!g.animationActive)
            action.available=true;mouseMove(neutral,15,15)
        }
        function test_reduced_motion_and_hide_stop() {
            const g=art(reduced);turns.target=g;turns.clear();
            mouseClick(reduced,55,17,Qt.LeftButton);compare(root.reducedCalls,1);wait(100)
            compare(g.rotationAngle,0);verify(!g.animationActive);compare(turns.count,0)
            const next=art(action);turns.target=next;turns.clear();
            mouseClick(action,60,17,Qt.LeftButton);tryVerify(()=>next.animationActive)
            action.visible=false;tryCompare(next,"animationActive",false);compare(next.rotationAngle,0)
            action.visible=true;wait(600);compare(turns.count,0);compare(next.rotationAngle,0)
        }
        function test_async_original_truthful_lifecycle() {
            const g=findChild(async,"repeatLoadingOuroborosArtwork"),staticGlyph=art(async);
            verify(g&&staticGlyph&&!staticGlyph.visible);
            mouseMove(async,65,17);wait(40);verify(!g.animationActive)
            mouseClick(async,65,17,Qt.LeftButton);compare(root.asyncCalls,1);compare(g.phase,"running")
            verify(life.advance(life.ticket,.5));compare(g.filledTailCount,3);tryVerify(()=>g.animationActive)
            wait(700);verify(g.animationActive);verify(!staticGlyph.animationActive)
            life.complete(life.ticket,"failure");tryCompare(g,"rotationAngle",0);compare(g.filledTailCount,3)
            mouseMove(neutral,15,15);mouseMove(async,65,17);mouseMove(neutral,15,15);tryCompare(g,"activeInk",C.Colors.red)
            mouseClick(async,65,17,Qt.LeftButton);compare(root.asyncCalls,2);tryVerify(()=>g.animationActive);compare(g.filledTailCount,0)
            life.complete(life.ticket,"success");tryCompare(g,"rotationAngle",0);compare(g.filledTailCount,6);verify(!g.animationActive)
        }
    }
}
