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
    property real collapsedHeight: 0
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
    function checkMachineGutter() {
        const rail=find(panel.contentItem, i=>i.centeredGutter===true && i.gutterContent===i.flickable);
        if (!check(!!rail,"actual centered Machine rail")) return false;
        const contentRight=rail.flickable.mapToItem(rail.parent,rail.flickable.width,0).x;
        const outerRight=rail.gutterHost.mapToItem(rail.parent,rail.gutterHost.width,0).x;
        const leftGap=rail.x-contentRight;
        const rightGap=outerRight-rail.x-rail.width;
        if (!check(leftGap>=0 && Math.abs(leftGap-rightGap)<0.5,"balanced gutter")) return false;
        const old=rail.flickable.contentY;
        if (!check(pointer.mouseClick(rail,rail.width/2,rail.height-8,Qt.LeftButton,Qt.NoModifier,0),"actual track click")) return false;
        if (!check(rail.flickable.contentY>old,"track click scrolls the active viewport")) return false;
        rail.flickable.contentY=old;
        console.info("TIMEW_MACHINE_GUTTER_PASS",panel.machineStoredViewOpen,leftGap,rightGap);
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
            if ((h.stage < 13 || h.stage >= 60) && !h.check(!panel.machineAutoRestoreBusy && !panel.machineAutoRestoreResult,"implicit restore dispatched")) return;
            switch (h.stage) {
            case 0:
                panel.toggle(); h.stage++; return;
            case 1:
                if (!h.mode("machine") || !h.click(h.mode("machine"))) return;
                h.stage=60; return;
            case 60: {
                if (!h.check(!h.find(panel.contentItem,i=>i.text==="MARK // READY TO CAPTURE")
                             && !h.find(panel.contentItem,i=>i.text==="READY // SAVE DESKTOP")
                             && !h.find(panel.contentItem,i=>i.text==="BRAVE // TAB COUNT PREVIEW")
                             && !!h.button("CUSTOMIZE"),"quiet actual capture page; controls remain")) return;
                const soul=h.find(panel.contentItem,i=>i.objectName==="managedHeaderSoul");
                if (!soul) return;
                if(!h.check(h.click(soul),"actual Soul header pointer"))return;
                h.stage=61;return;
            }
            case 61: {
                const popup=h.find(panel.contentItem,i=>i.objectName==="managedSoulInformation");
                if(!popup)return;
                if(!h.check(!!h.find(popup,i=>typeof i.text==="string" && i.text.includes("Customize previews the layout")
                         && i.text.includes("Managed Brave tab restoration requires a separate managed session capture")
                         && i.text.includes("Ordinary Save/Mark and manual tab counts do not record tabs")),"actual Soul help content"))return;
                const soul=h.find(panel.contentItem,i=>i.objectName==="managedHeaderSoul");
                if(!h.check(h.click(soul),"actual Soul unpin"))return;
                const custom=h.button("CUSTOMIZE");if(!custom)return;
                h.reveal(custom); pointer.mouseMove(custom,custom.width/2,custom.height/2,0,Qt.NoButton,Qt.NoModifier);
                h.stage=62;return;
            }
            case 62: {
                const b=h.button("CUSTOMIZE");if(!b)return;
                if(!h.check(h.click(b),"actual Customize pointer"))return;
                h.stage=63;return;
            }
            case 63: {
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineCustomOpen && !h.find(panel.contentItem,i=>i.text==="CHOOSE ITEMS // ORIGINAL WINDOW POSITIONS RETAINED")
                            && !!h.button("REFRESH CAPTURE"),"Customize controls without generic text"))return;
                const b=h.button("CUSTOMIZE // CLOSE");if(!b)return;
                h.reveal(b);if(!h.check(h.click(b),"close Customize"))return;
                console.info("TIMEW_CAPTURE_SOUL_HELP_NATIVE_PASS");h.stage=2;return;
            }
            case 2:
                if (!h.check(panel.menuOpen && panel.selectedMode==="machine","actual Machine mode")) return;
                if (++h.linger===1) panel.machineSaveAdvancedOpen=true;
                if (h.linger<4) return;
                if (!h.checkMachineGutter()) return;
                if(!h.check(!!h.find(panel.contentItem,i=>i.text==="BRAVE // TAB COUNT PREVIEW"),"legacy tab count remains in Advanced"))return;
                panel.machineSaveAdvancedOpen=false;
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
                if (!panel.machineAdvancedOpen) {
                    const details=h.button("DETAILS");
                    if (!details) return;
                    if (!h.check(!h.button("VERIFY SAVED GEOMETRY") && !h.button("REVIEW V2 // READ ONLY")
                                 && !h.button("LOCAL FRACTIONAL CAPTURES // READ ONLY")
                                 && !!h.button("RESTORE DESKTOP")
                                 && !!h.find(panel.contentItem,i=>i.objectName==="machineCheckpointRename"),
                                 "clean primary view, diagnostics hidden, rename and Restore remain")) return;
                    h.collapsedHeight=details.parent.parent.height;
                    h.reveal(details);
                    if (!h.check(h.click(details),"actual Details pointer")) return;
                    return;
                }
                const details=h.button("HIDE DETAILS");
                if (!details || !h.button("VERIFY SAVED GEOMETRY")) return;
                if (!h.check(details.parent.parent.height>h.collapsedHeight+120,"actual compact main content versus full diagnostic page")) return;
                if (!h.checkMachineGutter()) return;
                const b=h.button("SAVED METADATA");
                if (!b) return;
                if (!h.check(b.openArtworkEnabled && b.actionCaption==="Open Saved Metadata","key artwork and semantic caption")) return;
                h.reveal(b);
                if (!h.check(h.click(b),"actual Saved Metadata pointer")) return;
                h.stage++; return;
            case 7:
                if (panel.machineStoreBusy || !panel.machineOpenedCheckpoint) return;
                if (!h.check(panel.machineOpenedCheckpoint.read_only===true,"read-only saved metadata")) return;
                const verify=h.button("VERIFY SAVED GEOMETRY");
                if (!verify) return;
                h.reveal(verify);
                if (!h.check(h.click(verify),"actual Verify Saved Geometry pointer")) return;
                h.stage=70; return;
            case 70: {
                if (panel.machineSaveBridgeBusy) return;
                if (!h.check(panel.machineGeometryVerifyResult && panel.machineGeometryVerifyResult.read_only===true,"actual geometry verification receipt")) return;
                const review=h.button("REVIEW V2 // READ ONLY"); if(!review)return;
                h.reveal(review);
                if(!h.check(h.click(review),"actual Review V2 pointer"))return;
                h.stage=71; return;
            }
            case 71: {
                if(panel.machineV2ReviewBusy)return;
                if(!h.check(panel.machineV2ReviewResult && panel.machineV2ReviewResult.read_only===true,"actual V2 review receipt"))return;
                const fractional=h.button("LOCAL FRACTIONAL CAPTURES // READ ONLY"); if(!fractional)return;
                h.reveal(fractional);
                if(!h.check(h.click(fractional),"actual Local Fractional Captures pointer"))return;
                h.stage=72;return;
            }
            case 72: {
                if(panel.machineM5PreviewBusy)return;
                if (!h.check(panel.machineM5PreviewStatus!=="LOCAL PREVIEW NOT RUN // READ ONLY","actual local preview attempted")) return;
                const hide=h.button("HIDE DETAILS");if(!hide)return;
                h.reveal(hide);
                if(!h.check(h.click(hide),"actual Hide Details pointer"))return;
                h.stage=8;return;
            }
            case 8:
                if (!h.check(!panel.machineAdvancedOpen && !h.button("VERIFY SAVED GEOMETRY")
                             && !h.button("REVIEW V2 // READ ONLY")
                             && !h.button("LOCAL FRACTIONAL CAPTURES // READ ONLY")
                             && !!h.button("RESTORE DESKTOP"),"collapsed results, restore remains available"))return;
                console.info("TIMEW_STORED_DETAILS_NATIVE_PASS",h.collapsedHeight);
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
