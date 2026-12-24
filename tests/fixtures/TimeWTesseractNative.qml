// Stage at checkout root under private XDG state, Wayland and D-Bus.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: witness
    TestCase { id: input; when: false }
    TimeW {
        id: panel
        screen: Quickshell.screens[0]
        keyboardActive: false
        menuOpen: true
        selectedModeIndex: 5  // Settings avoids world/stopwatch queries.
        machineMarkerDraft: "synthetic sizing fixture"
    }
    property int phase: 0
    property int attempts: 0
    function find(item,name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = find(child,name);
            if (found) return found;
        }
        return null;
    }
    function check(ok,message) {
        if (!ok) { console.error("TIME_TESSERACT_FAIL",phase,message); Qt.exit(1) }
        return ok;
    }
    function fits(w,h) {
        const expectedH=Math.min(h,panel.screen.height-panel.frameTopInset-panel.glowGutter);
        const expectedW=Math.min(w,Math.floor(expectedH*0.58),panel.screen.width-13-2*panel.glowGutter);
        return panel.frameHeight===expectedH && panel.frameWidth===expectedW
            && panel.width<=panel.screen.width-13 && panel.height<=panel.screen.height;
    }
    Timer {
        interval: 250; repeat: true; running: true
        onTriggered: {
            if (++witness.attempts > 90) { witness.check(false,"deadline"); return; }
            const frame=witness.find(panel.contentItem,"timeManagedFrame");
            const cube=witness.find(frame,"managedHeaderCube");
            const menu=witness.find(frame,"tesseractMenu");
            const slider=witness.find(menu,"tesseractSizeSlider");
            if (!cube || (witness.phase > 0 && !menu) || panel.width!==panel.implicitWidth || panel.height!==panel.implicitHeight) return;
            switch(witness.phase) {
            case 0:
                if (!witness.check(!menu, "Tesseract is unconstructed before first use")) return;
                if (!witness.check(panel.resizeTick===0 && witness.fits(432,790)
                        && !panel.requestWindowSizeTick(-1) && !panel.requestWindowSizeTick(1.5),
                        "default stays fixed; rejects invalid ticks")) return;
                input.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,20);
                break;
            case 1: {
                if (!slider?.visible) return;
                const thumb=witness.find(slider,"selectorHardwareThumb");
                if (!thumb) return;
                if (!witness.check(menu.open && menu.ownerResizeStops.map(item=>item.tick).join(",")==="0,33,67,100"
                        && slider.maximumValue===100, "actual shared 0–100 controls mounted")) return;
                const start=thumb.mapToItem(slider,thumb.width/2,thumb.height/2);
                const end=thumb.parent.mapToItem(slider,thumb.x+thumb.width/2,slider.handleYForValue(50)+thumb.height/2);
                input.mousePress(slider,start.x,start.y,Qt.LeftButton,Qt.NoModifier,20);
                input.mouseMove(slider,end.x,end.y,40,Qt.LeftButton);
                input.mouseRelease(slider,end.x,end.y,Qt.LeftButton,Qt.NoModifier,20);
                break;
            }
            case 2: {
                const tick=panel.resizeTick;
                const ratio=(tick-33)/34;
                if (!witness.check(tick>=46 && tick<=54 && witness.fits(Math.round(560+100*ratio),Math.round(1020+160*ratio))
                        && panel.machineMarkerDraft==="synthetic sizing fixture" && panel.selectedMode==="settings",
                        "native drag lands at an intermediate portrait size without touching mode or draft")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,120);
                break;
            }
            case 3:
                if (!witness.check(panel.resizeTick===67 && witness.fits(660,1180),"wheel advances to inserted tall notch")) return;
                input.mouseWheel(cube,cube.width/2,cube.height/2,0,-120);
                break;
            case 4:
                if (!witness.check(panel.resizeTick===33 && witness.fits(560,1020),"wheel returns to expanded notch")) return;
                panel.requestWindowSize("large");
                break;
            case 5:
                if (!witness.check(panel.resizeTick===100 && witness.fits(760,1345),
                        "legacy large notch respects physical height and portrait width ceiling")) return;
                console.info("TIME_TESSERACT_NATIVE_PASS",panel.screen.height,panel.frameWidth,panel.frameHeight);
                Qt.quit(); return;
            }
            witness.phase++;
        }
    }
}
