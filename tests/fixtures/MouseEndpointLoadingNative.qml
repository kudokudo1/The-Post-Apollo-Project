import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "widgets/cpuplus"
import "components" as C

// Actual read-only endpoint catalog and mounted refresh control. Synthetic
// sysfs/udev and a read-only swaymsg fixture supply fictional device evidence.
ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    readonly property string home:Quickshell.env("HOME")
    Window {
        visible:true;width:630;height:740
        CpuPlusMouseButtonPane {id:pane;anchors.fill:parent}
    }
    TestEvent{id:pointer}
    Process {id:mutation;onExited:function(code){if(h.check(code===0,"private fixture transition"))h.stage++}}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("MOUSE_ENDPOINT_LOADING_FAIL",stage,msg,pane.queryState,pane.endpointScanPhase);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");stop();return;}
        const key=h.find(pane,"cpuMouseButtonRefresh"),art=h.find(key,"loadingOuroborosArtwork");
        if(!key||!art)return;
        switch(h.stage){
        case 0:
            if(pane.endpointScanBusy||pane.storeState==="loading")return;
            if(!h.check(pane.queryState==="ready"&&pane.groups.length===1&&pane.groups[0].endpoints.length===1
                 &&art.phase==="success"&&art.filledTailCount===6&&!art.animationActive&&key.available,"actual initial catalog fixture read"))return;
            mutation.exec(["/usr/bin/touch",h.home+"/fail-sway"]);
            h.stage=1;break;
        case 1:return;
        case 2:
            if(!h.check(h.click(key)&&pane.endpointScanBusy&&art.phase==="running"&&art.filledTailCount===0&&!key.available,"admitted actual repeated scan"))return;
            if(!h.check(!pane.refresh(),"same-event duplicate refused by owner"))return;
            h.click(key);h.stage=3;break;
        case 3:
            if(pane.endpointScanBusy)return;
            key.suppressHover=true;
            if(!h.check(pane.queryState==="unavailable"&&pane.groups.length===0&&art.phase==="failure"&&art.filledTailCount===0
                 &&Qt.colorEqual(art.activeInk,C.Colors.red)&&art.rotationAngle===0&&!art.animationActive,"actual read-only Sway query failure, red hollow"))return;
            key.suppressHover=false;
            mutation.exec(["/usr/bin/rm","--",h.home+"/fail-sway"]);
            h.stage=4;break;
        case 4:return;
        case 5:
            if(!h.check(h.click(key)&&pane.endpointScanBusy&&art.phase==="running"&&art.filledTailCount===0,"same retry starts clean"))return;
            h.stage=6;break;
        case 6:
            if(pane.endpointScanBusy)return;
            if(!h.check(pane.queryState==="ready"&&pane.groups.length===1&&art.phase==="success"&&art.filledTailCount===6,
                 "corrected actual endpoint read succeeds"))return;
            // Inert fixture-local draft: never save, learn or apply.
            pane.rows=[{slot:1,identifier:"fixture",kind:"pointer",code:275,action:"none",source:"qt-focused"}];
            if(!h.check(pane.dirty&&!key.available&&!pane.refresh(),"dirty guard remains exact"))return;
            h.click(key);
            if(!h.check(pane.rows.length===1&&pane.dirty,"disabled pointer cannot discard draft"))return;
            pane.rows=[];pane.pendingDocument={fixture:true};
            if(!h.check(!key.available&&!pane.refresh(),"pending document guard remains exact"))return;
            pane.pendingDocument=null;
            if(!h.check(h.click(key)&&pane.endpointScanBusy,"guard restored only after fixture draft cleared"))return;
            pane.visible=false;h.stage=7;break;
        case 7:
            if(!h.check(!art.animationActive&&art.rotationAngle===0&&!pane.learning&&!pane.nativePending&&pane.applyOwner.status==="idle",
                 "hidden stops motion; no learn or protected action"))return;
            if(pane.endpointScanBusy)return;
            console.info("MOUSE_ENDPOINT_LOADING_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));stop();break;
        }
    }}
}
