import QtQuick
import QtTest
import Quickshell
import "modules" as Modules

// Real mounted dock and Power menu. Never activate a destructive confirmation
// or run an external power command; only inspect/open/hover/cancel/close.
ShellRoot {
    id: harness
    TestEvent { id: pointer }
    property int step: 0
    property int cycle: 0
    property int ticks: 0
    property bool bottomMapped: false
    property var originalSamples: []
    PanelWindow {
        id: dock
        screen: Quickshell.screens[0]
        anchors { bottom: true; right: true }
        implicitWidth: 280
        implicitHeight: 65
        visible: harness.bottomMapped
        color: "#15151a"
    }
    Modules.Power {
        id: power
        screen: Quickshell.screens[0]
        dockHost: dock.contentItem
    }
    Timer { interval: 300; running: true; onTriggered: harness.bottomMapped=true }
    TextMetrics {
        id: dockInkMetrics
        text: power.dockButtonItem?.contentGlowSource?.text ?? ""
        font.family: power.dockButtonItem?.contentGlowSource?.font.family ?? ""
        font.pixelSize: power.dockButtonItem?.contentGlowSource?.font.pixelSize ?? 35
    }
    function check(ok, why) {
        if(!ok) {
            console.error("POWER_GLOW_LIFECYCLE_FAIL",step,cycle,why);
            Qt.callLater(()=>Qt.exit(1));
        }
        return ok;
    }
    function findText(item, word) {
        if(!item)return null;
        if(item.visible && item.text===word)return item;
        for(const child of item.children||[]) {
            const target=findText(child,word);
            if(target)return target;
        }
        return null;
    }
    function collect(item, name, list=[]) {
        if(!item)return list;
        if(item.objectName===name)list.push(item);
        for(const child of item.children||[])collect(child,name,list);
        return list;
    }
    function samplesIntact() {
        const shapes=collect(power.contentItem,"powerSurfaceSample");
        const glyphs=collect(power.contentItem,"powerGlyphSample");
        if(!check(shapes.length===7 && glyphs.length===6,"all 13 remaining actual custom safe samples"))return false;
        const effects=shapes.concat(glyphs);
        if(originalSamples.length===0)originalSamples=effects;
        for(let i=0;i<effects.length;i++) {
            const effect=effects[i], source=effect.safeSource;
            if(!check(effect===originalSamples[i] && !!source && source.parent===effect.parent,
                      "stable sibling source; never an ancestor"))return false;
            if(!check(effect.sourceAttached && effect.source===source,
                      "mapped safe source remains attached"))return false;
        }
        return true;
    }
    function findCancel(item) {
        if(!item || !item.visible)return null;
        if(item.label==="CANCEL" && item.cancelActive===true) return item;
        for(const child of item.children||[]) {
            const target=findCancel(child);
            if(target)return target;
        }
        return null;
    }
    function cancelIntact(button) {
        if(!button)return false;
        const arts=collect(button,"cancelStopArtwork");
        const hashes=collect(button,"cancelStopArtworkHash");
        return check(button.redDismissPress && arts.length===1 && hashes.length===1
            && hashes[0].safeSource===arts[0] && hashes[0].sourceAttached,
            "canonical visible Cancel and exact shared safe hash source");
    }
    function click(item) {
        return item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function hover(word) {
        const item=findText(power.contentItem,word);
        return item && pointer.mouseMove(item,item.width/2,item.height/2,0,Qt.NoButton,Qt.NoModifier);
    }
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            if(++harness.ticks>400){harness.check(false,"timeout");return}
            if(!dock.backingWindowVisible||!power.backingWindowVisible||!power.dockButtonItem?.visible)return;
            if(harness.step===0) {
                if(!harness.check(!power.menuOpen && harness.samplesIntact(),"resident closed safe sources"))return;
                const dockButton=power.dockButtonItem;
                const mark=dockButton.contentGlowSource;
                const extent=Math.max(dockInkMetrics.tightBoundingRect.width,dockInkMetrics.tightBoundingRect.height);
                if(!harness.check(dockButton.width===50 && dockButton.height===50 && mark.text==="⏻"
                    && extent>=31 && extent<=40 && Math.abs(mark.x+mark.width/2-dockButton.width/2)<1
                    && Math.abs(mark.y+mark.height/2-dockButton.height/2)<1,
                    "actual centered power glyph fits unchanged hitbox"))return;
                if(!harness.check(harness.click(power.dockButtonItem),"real dock pointer open"))return;
                harness.step=1;
            } else if(harness.step===1) {
                if(!harness.check(power.menuOpen&&!power.keyboardRequested&&harness.samplesIntact(),"open native menu"))return;
                if(!harness.check(harness.hover("Reboot"),"actual Reboot row hover"))return;
                harness.step=2;
            } else if(harness.step===2) {
                if(!harness.check(power.selectedIndex===3,"real Reboot selection"))return;
                if(!harness.check(harness.hover("Shutdown"),"actual Shutdown row hover"))return;
                harness.step=3;
            } else if(harness.step===3) {
                if(!harness.check(power.selectedIndex===4,"real Shutdown selection"))return;
                if(!harness.check(harness.click(power.dockButtonItem),"real dock pointer close"))return;
                harness.step=4;
            } else if(harness.step===4) {
                if(!harness.check(!power.menuOpen&&harness.samplesIntact(),"closed safe sources retained"))return;
                if(++harness.cycle<30)harness.step=0;
                else {if(!harness.check(harness.click(power.dockButtonItem),"confirmation test open"))return;harness.step=5;}
            } else if(harness.step===5) {
                if(!harness.check(power.menuOpen&&harness.click(harness.findText(power.contentItem,"Reboot")),"open Reboot confirmation only"))return;
                harness.step=6;
            } else if(harness.step===6) {
                if(!harness.check(power.confirmReboot&&!power.confirmShutdown&&harness.samplesIntact(),"Reboot safe overlay"))return;
                if(!harness.check(harness.cancelIntact(harness.findCancel(power.contentItem)) && harness.click(harness.findCancel(power.contentItem)),"cancel Reboot"))return;
                harness.step=7;
            } else if(harness.step===7) {
                if(!harness.check(!power.confirmReboot&&power.menuOpen&&harness.click(harness.findText(power.contentItem,"Shutdown")),"open Shutdown confirmation only"))return;
                harness.step=8;
            } else if(harness.step===8) {
                if(!harness.check(power.confirmShutdown&&!power.confirmReboot&&harness.samplesIntact(),"Shutdown safe overlay"))return;
                if(!harness.check(harness.cancelIntact(harness.findCancel(power.contentItem)) && harness.click(harness.findCancel(power.contentItem)),"cancel Shutdown"))return;
                harness.step=9;
            } else if(harness.step===9) {
                if(!harness.check(!power.confirmShutdown&&power.menuOpen&&harness.click(power.dockButtonItem),"close after cancel"))return;
                harness.step=10;
            } else {
                if(!harness.check(!power.menuOpen&&!power.confirmShutdown&&!power.confirmReboot&&!power.keyboardRequested&&harness.samplesIntact(),"no destructive action, stable close"))return;
                console.info("POWER_GLOW_LIFECYCLE_PASS",harness.cycle,"open/hover/close cycles and both actual confirmation cancels");
                Qt.callLater(()=>Qt.exit(0));
            }
        }
    }
}