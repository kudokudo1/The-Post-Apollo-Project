import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot {
    id: root
    TestEvent { id: pointer }
    QtObject { id: mixer; property bool menuOpen:false; property bool visible:menuOpen; property var screen:Quickshell.screens[0] }
    QtObject { id: shelf; property bool menuOpen:false; property bool visible:menuOpen; property var screen:Quickshell.screens[0] }
    MediaDeckW {
        id: instrument
        selectedOutput:Quickshell.screens[0]; menuOpen:false; panelWidth:360
        panelLeftMargin:255; panelTopMargin:145; splitHifiPlayers:false
        anchors.top:true; anchors.left:true
        cordsVisible:false; desktopMixerOwner:mixer; shelfMediaPortOwner:shelf
        desktopGearWorkspace:gear
    }
    ApolloSongGearWorkspace {
        id: gear
        deck: instrument
        observeHostUsbStorage:false
        hostUsbStorageOutput:Quickshell.screens[0]
    }
    readonly property var observer: gear.hostStorageObserver
    readonly property string identity: "1".repeat(64)
    property int phase:0
    property int ticks:0
    function need(ok,why) { if(!ok) throw Error(why); }
    function press(item) { pointer.mousePress(item,12,20,Qt.LeftButton,Qt.NoModifier,0); }
    function move(item) { pointer.mouseMove(item,37,38,20,Qt.LeftButton,Qt.NoModifier); }
    function release(item) { pointer.mouseRelease(item,12,20,Qt.LeftButton,Qt.NoModifier,0); }
    function drag(item) { press(item); move(item); release(item); }
    Timer { interval:250; running:true; repeat:true
        onTriggered: try {
            root.need(++root.ticks<80,"timeout phase "+root.phase);
            if (!gear.hostUsbStorageOutput) return;
            if (root.phase===0) {
                root.need(observer.accept({version:1,ok:true,devices:[{id:root.identity,mountState:"unmounted"}]}),"synthetic arrival");
                root.phase++; return;
            }
            const window=observer.visualWindows[0], layer=window?.looseLayerState, grip=window?.deviceGrip;
            if (!window?.visible || !layer || !grip) return;
            root.need(window.unit.deviceId===root.identity,"physical identity changed");
            switch(root.phase) {
            case 1:
                root.need(!gear.workOn(gear.hostUsbStorageOutput) && layer.layer==="bottom" && window.WlrLayershell.layer===WlrLayer.Bottom,"closed baseline");
                root.press(grip); root.move(grip); root.need(layer.layer==="bottom" && layer.grabActive,"closed grab stays bottom");
                mixer.menuOpen=true; root.phase++; break;
            case 2:
                root.need(gear.workOn(gear.hostUsbStorageOutput) && layer.grabActive && layer.layer==="bottom","opening during hold must not promote");
                root.release(grip); root.phase++; break;
            case 3:
                root.need(layer.layer==="bottom","closed-start release not promoted");
                root.drag(grip); root.phase++; break;
            case 4:
                root.need(layer.layer==="overlay" && window.WlrLayershell.layer===WlrLayer.Overlay,"Mixer-only pickup promotes actual window");
                shelf.menuOpen=true; mixer.menuOpen=false; root.phase++; break;
            case 5:
                root.need(gear.workOn(gear.hostUsbStorageOutput) && layer.layer==="overlay","Shelf keeps working scope");
                shelf.menuOpen=false; root.phase++; break;
            case 6:
                root.need(layer.layer==="bottom" && !gear.workOn(gear.hostUsbStorageOutput),"all closed demotes");
                instrument.menuOpen=true; root.phase++; break;
            case 7:
                root.need(gear.workOn(gear.hostUsbStorageOutput) && layer.layer==="bottom","HiFi open alone not implicit pickup");
                root.drag(grip); root.phase++; break;
            case 8:
                root.need(layer.layer==="overlay","HiFi-only pickup promotes");
                instrument.menuOpen=false; root.phase++; break;
            case 9:
                root.need(layer.layer==="bottom" && observer.units.length===1,"closing returns same actual visual");
                observer.accept({version:1,ok:true,devices:[]}); root.phase++; break;
            }
        } catch(e) { console.error("USB_STORAGE_LAYER_FAIL",String(e)); Qt.exit(1); }
    }
    Timer { interval:300; running:true; repeat:true
        onTriggered: if(root.phase===10 && observer.units.length===0 && observer.visualWindows.length===0) {
            console.warn("USB_STORAGE_LAYER_PASS"); Qt.quit();
        }
    }
}
