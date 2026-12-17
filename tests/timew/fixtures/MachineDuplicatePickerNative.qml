// Stage this file as shell.qml at a disposable checkout root. No live carrier.
import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "tests/timew/fixtures"

ShellRoot {
    FloatingWindow {
        implicitWidth: 310
        implicitHeight: 235
        visible: true
        MachineDuplicatePickerPrivate {
            id: picker
            anchors.fill: parent
        }
        TestCase {
            id: input
            when: false
            function insist(condition) { if (!condition) throw Error("TIMEW_PRIVATE_PICKER_FAILED"); }
            function equal(a,b) { if (a !== b) throw Error("TIMEW_PRIVATE_PICKER_FAILED " + a + " != " + b); }
            property var request: null
            function rect(x,y,w,h) { return {x:x,y:y,width:w,height:h}; }
            function row(ref, con, life, bounds, ws) {
                return {ref:ref, container:con, lifetime:life, generation:1, app:"org.example.Duplicate",
                    output:"FIXTURE-A", workspace:ws || "1", floating:true, fullscreen:false, rect:bounds};
            }
            function reply(req, patch) {
                return Object.assign({},req,{denyOnly:true,restoreAllowed:false},patch || {});
            }
            function start() {
                picker.clockTick = 1;
                picker.target = {checkpoint:"current-fixture",saved:"saved-second",app:"org.example.Duplicate",
                    output:"FIXTURE-A",workspace:"1",rect:rect(-50,21,510,490)};
                picker.observation = {checkpoint:"current-fixture",saved:"saved-second",id:"fixture-observation",
                    seat:"fictional-seat",session:"session-a",epoch:"epoch-a",expires:5,
                    rows:[row("first",10,"one",rect(-100,31,370,250)),
                          row("second",11,"two",rect(-360,96,420,255)),
                          row("wrong-ws",12,"three",rect(-80,70,600,500),"2"),
                          Object.assign(row("not-floating",13,"four",rect(-40,20,380,400)),{floating:false}),
                          Object.assign(row("fullscreen",14,"five",rect(-90,40,600,400)),{fullscreen:true})]};
            }
            function pickSecond() {
                request = null;
                wait(60);
                equal(picker.eligible.length, 2);
                const second = findChild(picker, "fixtureWindowRow1");
                insist(second);
                mouseClick(second, second.width / 2, second.height / 2);
                insist(!!request);
                equal(request.ref,"second");
                equal(request.container,11);
                return request;
            }
            function exercise() {
                picker.confirmationRequested.connect(value => request = value);
                start();
                let selected = pickSecond();
                insist(picker.acceptFixture(reply(selected)));
                equal(picker.preview.current.x,-360);
                equal(picker.preview.current.width,420);
                equal(picker.preview.saved.x,-50);
                equal(picker.preview.saved.width,510);
                const label = findChild(picker,"fixtureWindowComparison");
                insist(label.text.includes("CURRENT // -360, 96"));
                insist(!label.text.includes("epoch-a") && !label.text.includes("fictional-seat"));
                selected = pickSecond();
                insist(!picker.acceptFixture(reply(selected,{before:rect(-100,31,370,250)})));
                insist(!picker.preview);
                selected = pickSecond();
                insist(!picker.acceptFixture(reply(selected,{restoreAllowed:true})));
                selected = pickSecond();
                picker.target = Object.assign({},picker.target,{saved:"chosen-elsewhere"});
                insist(!picker.acceptFixture(reply(selected)));
                start();
                selected = pickSecond();
                picker.observation = Object.assign({},picker.observation,{epoch:"replacement"});
                insist(!picker.acceptFixture(reply(selected)));
                start();
                selected = pickSecond();
                picker.clockTick = 6;
                insist(!picker.acceptFixture(reply(selected)));
                start();
                selected = pickSecond();
                picker.observation = Object.assign({},picker.observation,{rows:[
                    picker.observation.rows[0],row("second",11,"replacement",rect(-360,96,420,255))]});
                insist(!picker.acceptFixture(reply(selected)));
                start();
                selected = pickSecond();
                picker.visible = false;
                insist(!picker.acceptFixture(reply(selected)));
                console.info("TIMEW_DUPLICATE_PICKER_NATIVE_PASS");
                Qt.quit();
            }
        }
        Timer { interval: 350; running: true; onTriggered: input.exercise() }
    }
}
