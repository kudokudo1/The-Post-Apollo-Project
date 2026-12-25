import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    property var activeOutput: Quickshell.screens[0]
    ApolloSongUsbStorageDesktop { id: observer; output:witness.activeOutput; observing:true }
    readonly property string identity:"a".repeat(64)
    property int phase:0
    property int ticks:0
    property int ticksAt:0
    property var original:null
    property var originalModel:null
    property var originalWindow:null
    property point savedPose
    function require(ok,why){if(!ok)throw Error(why)}
    Timer {
        id: timer; interval:150; running:true;repeat:true
        onTriggered:try {
            if (++witness.ticks>125) throw Error("timeout stage "+witness.phase);
            const current=observer.units[0], window=observer.visualWindows[0];
            switch(witness.phase) {
            case 0:
                if(!observer.inventoryKnown || !window?.visible || !current)return;
                witness.require(observer.units.length===1 && observer.visualWindows.length===1 && current.deviceId===witness.identity,"initial exact device");
                witness.original=current;witness.originalModel=observer.units;witness.originalWindow=window;
                current.position=Qt.point(179,233);current.angle=100;current.noseExtended=true;
                witness.savedPose=current.position;witness.ticksAt=witness.ticks;witness.phase++;return;
            case 1:
                // Keep a real native window through several replay intervals.
                if(witness.ticks-witness.ticksAt<10)return;
                witness.require(observer.units===witness.originalModel && current===witness.original && window===witness.originalWindow
                    && current.position===witness.savedPose && current.angle===100 && current.noseExtended,"replay recreated or reset known object");
                // Simulate a receiver/model rebuild while the same watch
                // process remains alive and its physical snapshot is unchanged.
                observer.units=[];observer.inventoryKnown=false;witness.original.destroy();witness.phase++;return;
            case 2:
                if(!observer.inventoryKnown || !window?.visible || !current)return;
                witness.require(observer.units.length===1 && observer.visualWindows.length===1 && current.deviceId===witness.identity
                    && current!==witness.original && current.mountState==="mounted" && current.presentKnown,"unchanged physical snapshot did not rebuild exactly once");
                witness.original=current;witness.originalModel=observer.units;witness.originalWindow=window;
                witness.savedPose=current.position;witness.activeOutput=null;witness.ticksAt=witness.ticks;witness.phase++;return;
            case 3:
                if(witness.ticks-witness.ticksAt<6)return;
                witness.require(observer.units===witness.originalModel && current===witness.original && !window.visible,"output loss deleted observed device");
                witness.activeOutput=Quickshell.screens[0];witness.phase++;return;
            case 4:
                if(!window?.visible)return;
                witness.require(current===witness.original && window===witness.originalWindow && current.position===witness.savedPose,"output recovery altered exact device pose");
                observer.markUnknown();witness.require(!observer.inventoryKnown && !current.presentKnown,"unknown transition");witness.phase++;return;
            case 5:
                if(!observer.inventoryKnown)return;
                witness.require(current===witness.original && window===witness.originalWindow && current.presentKnown && current.mountState==="mounted","unknown recovery created substitute");
                observer.observing=false;witness.ticksAt=witness.ticks;witness.phase++;return;
            case 6:
                if(witness.ticks-witness.ticksAt<6)return;
                witness.require(current===witness.original && !observer.inventoryKnown,"stop retired physical receipt");
                observer.observing=true;witness.phase++;return;
            case 7:
                if(!observer.inventoryKnown)return;
                witness.require(observer.units.length===1 && observer.visualWindows.length===1 && current===witness.original
                    && window===witness.originalWindow && current.presentKnown && current.mountState==="mounted" && current.position===witness.savedPose,"worker restart duplicate/reset");
                timer.running=false;console.info("USB_STORAGE_REPLAY_NATIVE_PASS");Qt.exit(0);return;
            }
        }catch(e){timer.running=false;console.error("USB_STORAGE_REPLAY_NATIVE_FAIL",witness.phase,e,e.stack);Qt.exit(1);}
    }
}
