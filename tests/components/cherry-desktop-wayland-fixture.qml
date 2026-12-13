import QtQuick
import Quickshell
import "modules" as Modules

ShellRoot {
    Modules.HyperVoice { id: cherry; screen: Quickshell.screens[0] || null }
    Timer {
        interval: 200; repeat: true; running: true
        property int phase: 0
        property int ticks: 0
        function check(ok,msg) { if(!ok) throw Error(msg); }
        onTriggered: {
            try {
                if(++ticks>60) throw Error("bounded desktop deadline");
                if(!cherry.screen) return;
                switch(phase) {
                case 0:
                    check(!cherry.menuOpen && !cherry.heldCompactPreview && !cherry.heldPreviewMounted,"legacy default");
                    check(cherry.toggle(),"open original reader");
                    break;
                case 1:
                    check(cherry.legacyReaderPresented && !cherry.heldPreviewMounted,"original reader mounted");
                    check(!cherry.selectHeldCompactPreview(true),"no swap while open");
                    check(cherry.requestClose(true),"close original");
                    break;
                case 2:
                    check(cherry.selectHeldCompactPreview(true) && cherry.toggle(),"select held preview while closed");
                    break;
                case 3:
                    check(cherry.heldPreviewMounted && !cherry.heldPreviewInteractive
                        && !cherry.legacyReaderPresented && !cherry.talkAvailable,"compact held surface");
                    check(!cherry.selectHeldCompactPreview(false),"no swap while preview open");
                    check(cherry.requestClose(true),"close held preview");
                    break;
                case 4:
                    check(!cherry.heldPreviewMounted && cherry.selectHeldCompactPreview(false),"preview retired");
                    check(cherry.toggle(),"reopen original reader");
                    break;
                case 5:
                    check(cherry.legacyReaderPresented && !cherry.heldPreviewMounted
                        && !cherry.heldPreviewInteractive && !cherry.tomographVoiceBusy,"legacy restored, audio idle");
                    check(cherry.requestClose(true),"final close");
                    console.info("CHERRY_DESKTOP_WAYLAND_PASS"); stop(); Qt.quit(); return;
                }
                phase++;
            } catch(e) { console.error("CHERRY_DESKTOP_WAYLAND_FAIL "+e.message); stop(); Qt.exit(1); }
        }
    }
}
