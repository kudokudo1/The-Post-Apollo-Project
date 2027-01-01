// Runs only in a disposable headless compositor and private XDG home.
import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property int linger: 0
    TestEvent { id: pointer }
    TimeW {
        id: panel
        menuOpen: false
        screen: Quickshell.screens[0]
        keyboardActive: true
    }
    function find(item, predicate) {
        if (!item || !item.visible) return null;
        if (predicate(item)) return item;
        for (const child of item.children ?? []) {
            const result = find(child, predicate);
            if (result) return result;
        }
        return null;
    }
    function mode(key) { return find(panel.contentItem, i=>i.objectName==="timeMainMode_"+key); }
    function button(label) { return find(panel.contentItem, i=>i.label===label && i.available===true && i.width>0 && i.height>0); }
    function click(item) {
        return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function reveal(item) {
        if (!item) return false;
        for (let parent=item.parent; parent; parent=parent.parent) {
            if (typeof parent.contentY === "number" && parent.contentItem) {
                const p=item.mapToItem(parent.contentItem,item.width/2,item.height/2);
                parent.contentY=Math.max(0,Math.min(parent.contentHeight-parent.height,p.y-parent.height/2));
                return true;
            }
        }
        return true;
    }
    function check(ok,msg) {
        if (!ok) { console.error("TIMEW_PASSIVE_NATIVE_FAIL",stage,msg); Qt.exit(1); }
        return ok;
    }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            if (++h.ticks>160) { h.check(false,"deadline"); return; }
            if (h.stage < 13 && !h.check(!panel.machineAutoRestoreBusy && !panel.machineAutoRestoreResult,"implicit restore dispatched")) return;
            switch (h.stage) {
            case 0:
                panel.toggle(); h.stage++; return;
            case 1:
                if (!h.mode("machine") || !h.click(h.mode("machine"))) return;
                h.stage++; return;
            case 2:
                if (!h.check(panel.menuOpen && panel.selectedMode==="machine","actual Machine mode")) return;
                if (++h.linger<4) return;
                panel.toggle(); h.stage++; return;
            case 3:
                if (!h.check(!panel.menuOpen,"closed")) return;
                panel.toggle(); h.stage++; return;
            case 4: {
                const b=h.button("STORED"); if (!b) return;
                h.reveal(b); h.stage++; return;
            }
            case 5:
                if (!h.check(h.click(h.button("STORED")),"actual history pointer")) return;
                h.stage++; return;
            case 6:
                if (panel.machineStoreBusy || panel.machineSaveBridgeBusy || !panel.machineSavedItem) return;
                if (!h.check(panel.machineStoredViewOpen && panel.machineSavedCheckpoints.length===1,"actual private store read")) return;
                // The same public read-only owner entry points as the controls.
                panel.machineOpenSavedCheckpoint(); h.stage++; return;
            case 7:
                if (panel.machineStoreBusy || !panel.machineOpenedCheckpoint) return;
                if (!h.check(panel.machineOpenedCheckpoint.read_only===true,"read-only saved metadata")) return;
                panel.machineRequestM5Preview(); h.stage++; return;
            case 8:
                if (panel.machineM5PreviewBusy) return;
                if (!h.check(panel.machineM5PreviewStatus!=="LOCAL PREVIEW NOT RUN // READ ONLY","actual local preview attempted")) return;
                if (!h.click(h.mode("settings"))) return;
                h.stage++; return;
            case 9:
                if (!h.check(panel.selectedMode==="settings","other mode")) return;
                if (!h.click(h.mode("machine"))) return;
                h.stage++; return;
            case 10:
                if (!h.check(panel.selectedMode==="machine" && panel.machineStoredViewOpen,"history remains selected")) return;
                panel.toggle(); h.stage++; return;
            case 11:
                panel.toggle(); h.linger=0; h.stage++; return;
            case 12:
                if (++h.linger<5) return;
                if (!h.check(panel.machineSavedItem && !panel.machineAutoRestoreBusy,"reopened history is passive")) return;
                if (!h.reveal(h.button("RESTORE DESKTOP"))) return;
                console.info("TIMEW_PASSIVE_OPEN_PHASE_PASS"); h.stage++; return;
            case 13:
                if (!h.check(h.click(h.button("RESTORE DESKTOP")),"actual deliberate Restore pointer")) return;
                h.stage++; return;
            case 14:
                if (!h.check(panel.machineAutoRestoreBusy,"one explicit restore is active")) return;
                panel.toggle(); h.stage++; return;
            case 15:
                panel.toggle(); h.stage++; return;
            case 16:
                if (panel.machineAutoRestoreBusy) return;
                if (!h.check(panel.machineAutoRestoreResult && panel.machineAutoRestoreResult.counts.skipped===1,"actual controlled launcher failure result")) return;
                h.linger=0; h.stage++; return;
            case 17:
                if (++h.linger<5) return;
                if (!h.check(!panel.machineAutoRestoreBusy,"no reopen replay")) return;
                console.info("TIMEW_PASSIVE_OPEN_NATIVE_PASS"); Qt.quit(); return;
            }
        }
    }
}
