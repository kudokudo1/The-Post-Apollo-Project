import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent { id: pointer }
    TestCase { id: waitForPaint; when:false }
    ApolloSongUsbStorageDesktop { id: observer; output: Quickshell.screens[0]; observing:false }
    readonly property string a: "a".repeat(64)
    readonly property string b: "b".repeat(64)
    property var first: null
    property point start
    property point moved
    function packet(rows) { return {version:1,ok:true,devices:rows}; }
    function row(id,state) {return {id,mountState:state};}
    function need(ok,why) { if (!ok) throw Error(why); }
    Timer { interval:300; running:true; repeat:true
        property int step:0
        onTriggered: try {
            switch(step) {
            case 0:
                witness.need(observer.accept(witness.packet([])) && observer.units.length===0,"empty result");
                witness.need(observer.accept(witness.packet([witness.row(witness.a,"unmounted")])),"one exact plug");
                witness.first=observer.units[0]; step++; return;
            case 1:{
                witness.need(observer.units.length===1 && observer.visualWindows.length===1,"one observed desktop visual");
                const win=observer.visualWindows[0], grip=win.deviceGrip;
                witness.need(win.visible && win.unit===witness.first && win.mountCaption==="NOT MOUNTED","exact physical device and unmounted caption");
                witness.start=Qt.point(grip.x+grip.width/2,grip.y+grip.height/2);
                pointer.mousePress(grip,12,20,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(grip,42,42,10,Qt.LeftButton,Qt.NoModifier);
                waitForPaint.wait(150);
                pointer.mouseRelease(grip,42,42,Qt.LeftButton,Qt.NoModifier,0);
                step++;return;
            }
            case 2:
                witness.moved=observer.units[0].position;
                const box=observer.visualWindows[0].headBounds;
                witness.need(box.x+box.width/2>witness.start.x+20 && box.y+box.height/2>witness.start.y+12 && Math.abs(observer.units[0].angle-180)>10,"real pointer drag changes representation position and orientation");
                observer.accept(witness.packet([witness.row(witness.a,"mounted"),witness.row(witness.b,"unmounted")]));
                step++;return;
            case 3:
                witness.need(observer.visualWindows.length===2 && observer.units[0]===witness.first && observer.units[0].position===witness.moved,"second device and first exact pose preserved");
                witness.need(observer.visualWindows[0].mountCaption==="MOUNTED","mount status updates in place");
                witness.need(!observer.accept(witness.packet([witness.row(witness.a,"mounted"),witness.row(witness.a,"mounted")])),"duplicate snapshot rejected");
                witness.need(observer.visualWindows.length===2 && !observer.inventoryKnown && observer.visualWindows[0].mountCaption==="PRESENCE UNKNOWN","malformed snapshot not false unplug or mount");
                observer.accept(witness.packet([witness.row(witness.b,"unknown")])); step++;return;
            case 4:
                witness.need(observer.units.length===1 && observer.visualWindows.length===1 && observer.units[0].deviceId===witness.b && observer.visualWindows[0].mountCaption==="MOUNT UNKNOWN","exact unplug retires one only");
                observer.accept(witness.packet([])); step++;return;
            case 5:
                witness.need(observer.units.length===0 && observer.visualWindows.length===0,"last unplug destroys desktop object");
                console.warn("APOLLOSONG_USB_STORAGE_NATIVE_PASS"); Qt.quit(); return;
            }
        } catch(e) { console.error("APOLLOSONG_USB_STORAGE_NATIVE_FAIL",String(e)); Qt.exit(1); }
    }
}
