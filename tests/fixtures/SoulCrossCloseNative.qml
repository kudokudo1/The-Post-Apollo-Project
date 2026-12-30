import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_CROSS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>80){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft;
    if(h.step===1){
        const header=h.get("managedHeaderClose"),tab=h.get("soulArtboardTabClose_square-1");
        if(!header||!tab)return;
        if(!h.check(header.label==="\u0F12\uFE0E"&&tab.label===header.label&&tab.accentColor===header.accentColor&&tab.width>=18&&tab.height>=20,"same exact native cross and hit target"))return;
        h.busy=true;h.get("soulWidgetFrame").grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/soul-cross-close.png"),"visual proof"))return;h.busy=false;h.step=2;});return;
    }
    if(h.step===2){if(!h.check(h.click(h.get("soulArtboardTabClose_square-1")),"actual tab cross click"))return;h.step++;return;}
    if(h.step===3){if(!h.check(a.boardIds.length===1&&a.closedIds.includes("square-1")&&a.openBoardIds.length===0&&window.menuOpen,"close retains document and window"))return;if(!h.check(a.reopenTab("square-1"),"actual reopen owner"))return;h.step++;return;}
    if(h.step===4){if(!h.get("soulArtboardTabClose_square-1"))return;if(!h.check(h.click(h.get("managedHeaderClose")),"actual header close"))return;h.step++;return;}
    if(h.step===5){if(!h.check(!window.menuOpen&&a.boardIds.length===1&&a.openBoardIds.length===1,"header close retains document"))return;console.warn("SOUL_CROSS_PASS");Qt.quit();}
 }}
}
