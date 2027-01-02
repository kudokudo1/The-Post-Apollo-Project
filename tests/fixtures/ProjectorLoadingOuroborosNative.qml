import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

// The real Projector owner, real Tesseract button, and original bounded
// GET_OUTPUTS reader. The runner supplies only a private compositor/socket.
ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property bool expectFailure: Quickshell.env("PA_LOADING_FAILURE") === "1"
    TestEvent { id: pointer }
    Spatial.SwayOutputObserver { id: observer }
    ProjectorW {
        id: proj
        screen: Quickshell.screens[0]
        outputObserver: observer
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const result = find(child,name); if(result) return result;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("LOADING_OWNER_FAIL "+label); Qt.callLater(()=>Qt.exit(1)); }
        return ok;
    }
    Component.onCompleted: proj.menuOpen = true
    Timer {
        interval: 100; repeat: true; running: true
        onTriggered: {
            if (++h.ticks>100) { h.check(false,"timeout stage "+h.stage); stop();return; }
            const frame=h.find(proj.contentItem,"projectorWidgetFrame");
            const chrome=h.find(frame,"managedWidgetChrome");
            const cube=h.find(chrome,"managedHeaderCube");
            const menu=h.find(chrome,"tesseractMenu");
            const button=h.find(chrome,"tesseractOutputSample");
            const art=h.find(button,"loadingOuroborosArtwork");
            if(h.stage===0) {
                if(!cube || !cube.visible || !cube.width)return;
                if(!h.check(pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0),"open actual Tesseract"))return;
                h.stage=1;
            } else if(h.stage===1) {
                if(!menu || !button || !button.visible || !art)return;
                const scroll=menu.trayLocalScroller;
                if(!scroll || !scroll.contentItem)return;
                const position=button.mapToItem(scroll.contentItem,0,0);
                scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,position.y-12));
                h.stage=2;
            } else if(h.stage===2) {
                if(!h.check(button.available && observer.status==="idle" && art.phase==="idle" && art.filledTailCount===0 && art.rotationAngle===0,"idle owner and hollow icon"))return;
                if(!h.check(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0),"real sample pointer"))return;
                if(!h.check(observer.busy && art.phase==="running" && !button.available && art.filledTailCount===0 && art.animationActive,"actual owner busy, unknown progress and exact disabled guard: "+[observer.status,art.phase]))return;
                h.stage=3;
            } else if(h.stage===3) {
                if(observer.busy)return;
                const expected=h.expectFailure?"unavailable":"sampled";
                if(!h.check(observer.status===expected && art.phase===(h.expectFailure?"failure":"success")
                    && art.filledTailCount===(h.expectFailure?0:6) && !art.animationActive && art.rotationAngle===0 && button.available,
                    "actual terminal state "+[observer.status,observer.reason,art.phase,art.filledTailCount,art.rotationAngle,button.available]))return;
                console.info("LOADING_OWNER_PASS "+expected);
                Qt.callLater(()=>Qt.exit(0));stop();
            }
        }
    }
}
