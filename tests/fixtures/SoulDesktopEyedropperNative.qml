import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property int before:0
    TestEvent{id:pointer}
    SoulArtboardDraft{id:doc}
    SoulLayoutDraft{id:layout}
    PanelWindow{
        id:window;screen:Quickshell.screens[0]
        anchors{bottom:true;right:true}
        implicitWidth:260;implicitHeight:180;exclusiveZone:0;color:"#14101f"
        WlrLayershell.layer:WlrLayer.Overlay
        SoulToolGroupPane{id:tools;anchors.fill:parent;draft:layout;doc:doc}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const hit=find(c,name);if(hit)return hit;}return null;}
    function check(ok,label){if(!ok){console.error("SCREEN_PICKER_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer{interval:200;running:true;repeat:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout "+h.step);return;}
        const ink=layout.colorDraft,pane=h.find(tools,"soulDesktopEyedropper"),button=h.find(tools,"soulDesktopEyedropperPick");
        if(h.step===0){layout.togglePaneButton(3,7);ink.selectHex("#112233");h.step++;return;}
        if(!pane||!button)return;
        if(h.step===1){h.before=ink.colorHistory.length;if(!h.check(h.click(button),"actual P2 desktop picker button"))return;h.step++;return;}
        if(h.step===2){if(!h.check(pane.picking,"explicit one-shot picker launched"))return;console.info("SCREEN_PICKER_WAIT_APP");h.step++;return;}
        if(h.step===3){
            if(pane.picking)return;
            if(!h.check(ink.selectedHex==="#1357A9"&&ink.colorHistory.length===h.before+1,"separate client exact picked pixel "+ink.selectedHex+" "+pane.notice))return;
            ink.selectSlot("secondary");h.before=ink.colorHistory.length;
            if(!h.check(h.click(button),"second explicit picker"))return;h.step++;return;
        }
        if(h.step===4){if(!h.check(pane.picking,"second point started"))return;console.info("SCREEN_PICKER_WAIT_DESKTOP");h.step++;return;}
        if(h.step===5){
            if(pane.picking)return;
            if(!h.check(ink.selectedHex==="#2468AC"&&ink.slotHex("primary")==="#1357A9"&&ink.colorHistory.length===h.before+1,"desktop exact RGB and independent primary "+ink.selectedHex+" "+pane.notice))return;
            h.before=ink.colorHistory.length;if(!h.check(h.click(button),"third explicit picker"))return;h.step++;return;
        }
        if(h.step===6){if(!h.check(pane.picking,"cancel pick launched"))return;console.info("SCREEN_PICKER_WAIT_CANCEL");h.step++;return;}
        if(h.step===7){
            if(pane.picking)return;
            if(!h.check(ink.selectedHex==="#2468AC"&&ink.colorHistory.length===h.before&&pane.notice==="SAMPLE CANCELLED","Escape preserves exact chosen ink/history "+pane.notice))return;
            console.info("SCREEN_PICKER_NATIVE_PASS");Qt.quit();
        }
    }}
}
