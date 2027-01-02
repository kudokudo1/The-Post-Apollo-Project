import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "widgets/cpuplus"
import qs.services.input
import "components" as C

// Actual mounted overview, real hardware inventory reader, synthetic sysfs
// and udev mounted by runner. No actual input device or capture is accessed.
ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    readonly property string fixture:Quickshell.env("HOME")+"/fixture-sys"
    Window {
        visible:true;width:450;height:460
        CpuPlusHardwareInventoryPane {id:pane;anchors.fill:parent;area:"overview"}
        Rectangle {id:neutral;x:406;y:416;width:40;height:40;z:10;color:C.Colors.dark}
    }
    TestEvent{id:pointer}
    Process {
        id:mutation
        onExited: function(code){if(h.check(code===0,"synthetic sysfs mutation"))h.stage++}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("HARDWARE_LOADING_FAIL",stage,msg,HardwareInventory.status,HardwareInventory.discoveryLoadingPhase);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function leave(i){pointer.mouseMove(neutral,20,20,40,Qt.NoButton,Qt.NoModifier)}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");stop();return}
        const key=h.find(pane,"cpuHardwareInventoryRefresh"),art=h.find(key,"loadingOuroborosArtwork");
        if(!key||!art)return;
        switch(h.stage){
        case 0:
            if(!h.check(key.available&&art.phase==="idle"&&art.filledTailCount===0&&art.rotationAngle===0,"idle default"))return;
            if(!h.check(h.click(key)&&HardwareInventory.busy&&art.phase==="running"&&!key.available&&art.filledTailCount===0,"actual read, busy guarded"))return;
            h.click(key);h.stage++;break;
        case 1:
            if(HardwareInventory.busy)return;
            if(!h.check(HardwareInventory.status==="ok"&&HardwareInventory.groups.length===1&&art.phase==="success"&&art.filledTailCount===6&&art.rotationAngle===0,
                "exact successful synthetic hardware read"))return;
            mutation.exec(["/usr/bin/ln","-s","../../devices/missing",h.fixture+"/class/input/event99"]);
            h.stage=2;break;
        case 2:return;
        case 3:
            if(!h.check(h.click(key)&&HardwareInventory.busy&&art.phase==="running"&&art.filledTailCount===0,"actual same refresh with one missing endpoint"))return;
            h.stage=4;break;
        case 4:
            if(HardwareInventory.busy)return;
            h.leave(key);
            if(!h.check(Qt.colorEqual(art.activeInk,key.hovered?C.Colors.orange:C.Colors.red),"existing hover tint overrides failure ink only while hovered"))return;
            // Offscreen TestEvent keeps its synthetic hover across disabling
            // and re-enabling the MouseArea. Exercise the actual normal
            // non-hover semantic state without inventing a second handler.
            key.suppressHover=true;
            if(!h.check(HardwareInventory.status==="partial"&&HardwareInventory.groups.length===1&&HardwareInventory.errors.length===1
                 &&art.phase==="failure"&&art.filledTailCount===0&&!art.animationActive&&Qt.colorEqual(art.activeInk,C.Colors.red),
                 "actual partial outcome never reports complete "+[HardwareInventory.groups.length,HardwareInventory.errors.length,art.phase,art.filledTailCount,art.animationActive,art.activeInk,key.hovered,key.pressed,art.rotationAngle]))return;
            key.suppressHover=false;
            mutation.exec(["/usr/bin/rm","--",h.fixture+"/class/input/event99"]);
            h.stage=5;break;
        case 5:return;
        case 6:
            if(!h.check(h.click(key)&&HardwareInventory.busy&&art.phase==="running"&&art.filledTailCount===0,"exact same retry"))return;
            h.stage=7;break;
        case 7:
            if(HardwareInventory.busy)return;
            if(!h.check(HardwareInventory.status==="ok"&&HardwareInventory.errors.length===0&&art.phase==="success"&&art.filledTailCount===6&&!art.animationActive,
                 "corrected private retry full"))return;
            if(!h.check(h.click(key)&&HardwareInventory.busy,"genuine scan before hide"))return;
            pane.visible=false;h.stage=8;break;
        case 8:
            if(!h.check(!art.animationActive&&art.rotationAngle===0,"hidden owner no animation"))return;
            if(HardwareInventory.busy)return;
            console.info("HARDWARE_LOADING_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));stop();break;
        }
    }}
}
