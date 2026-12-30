import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property string original:""
    property int undoCount:0
    TestEvent {id:pointer}
    PanelWindow {
        id:window
        screen:Quickshell.screens[0]
        anchors {bottom:true;right:true}
        implicitWidth:900;implicitHeight:340
        exclusiveZone:0;color:"transparent"
        WlrLayershell.layer:WlrLayer.Overlay
        CreationStationSurface {id:surface;anchors.fill:parent;menuOpen:true}
    }
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const result=find(child,name);if(result)return result;}
        return null;
    }
    function check(ok,label){
        if(!ok){console.error("SCREEN_PICKER_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    function click(item){return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {
        interval:200;running:true;repeat:true
        onTriggered:{
            if(++h.ticks>160){h.check(false,"timeout step "+h.step);return;}
            const pane=h.find(surface,"creationStationPalettePane"),draft=surface.paletteDraftLoader.item;
            const button=h.find(pane,"creationStationScreenPick");
            if(!pane||!draft||!button)return;
            switch(h.step){
            case 0:
                h.original=draft.selectedHex;h.undoCount=draft.undoActions.length;
                if(!h.check(h.click(button),"actual Palette pick button"))return;
                h.step++;return;
            case 1:
                if(!h.check(pane.screenPicking,"explicit one-shot picker started"))return;
                console.info("SCREEN_PICKER_WAIT_APP");h.step++;return;
            case 2:
                if(pane.screenPicking)return;
                if(!h.check(draft.selectedHex==="#1357A9"&&draft.undoActions.length===h.undoCount+1,
                    "separate Wayland client exact clicked color "+draft.selectedHex+" "+pane.screenNotice))return;
                if(!h.check(draft.undoEdit()&&draft.selectedHex===h.original&&draft.redoEdit()&&draft.selectedHex==="#1357A9",
                    "one ordinary undo/redo transaction"))return;
                if(!h.check(h.click(button),"second explicit pick"))return;
                h.step++;return;
            case 3:
                if(!h.check(pane.screenPicking,"second pick started"))return;
                console.info("SCREEN_PICKER_WAIT_DESKTOP");h.step++;return;
            case 4:
                if(pane.screenPicking)return;
                if(!h.check(draft.selectedHex==="#2468AC"&&draft.undoActions.length===h.undoCount+2,
                    "desktop exact clicked RGB "+draft.selectedHex+" "+pane.screenNotice))return;
                if(!h.check(h.click(button),"explicit cancel rehearsal"))return;
                h.step++;return;
            case 5:
                if(!h.check(pane.screenPicking,"cancel pick started"))return;
                console.info("SCREEN_PICKER_WAIT_CANCEL");h.step++;return;
            case 6:
                if(pane.screenPicking)return;
                if(!h.check(draft.selectedHex==="#2468AC"&&draft.undoActions.length===h.undoCount+2
                    &&pane.screenNotice==="SAMPLE CANCELLED","Escape cancellation preserves draft and history "+pane.screenNotice))return;
                console.info("SCREEN_PICKER_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
            }
        }
    }
}
