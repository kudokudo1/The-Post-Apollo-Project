// Runs only in a disposable headless compositor and private XDG home.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"

ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property int linger: 0
    property real collapsedHeight: 0
    property var categoryReview: null
    property string namedLabel: ""
    property bool seatInputDone: false
    property bool repeatFailureArmed: false
    property bool storedRepeatTested: false
    property string storedRepeatId: ""
    property int captureReadGeneration: 0
    property int storedReadGeneration: 0
    Process { id: repeatArm; onExited: code => { if(code!==0) h.check(false,"private repeat failure arm failed"); else h.repeatFailureArmed=true; } }
    Process { id: seatInput; onExited: code => { if(code!==0) h.check(false,"private seat input failed"); else h.seatInputDone=true; } }
    TestEvent { id: pointer }
    // Two real, disposable xdg windows map only during the selected-save phase.
    FloatingWindow { visible: (h.stage>=18 && h.stage<=23) || h.stage===181 || h.stage===182 || h.stage===183; title: "Synthetic selection A"; implicitWidth: 180; implicitHeight: 90 }
    FloatingWindow { visible: (h.stage>=18 && h.stage<=23) || h.stage===181 || h.stage===182 || h.stage===183; title: "Synthetic selection B"; implicitWidth: 180; implicitHeight: 90 }
    TimeW {
        id: panel
        menuOpen: false
        screen: Quickshell.screens[0]
        keyboardActive: true
        resizeTick: screen.height > 1000 ? 67 : 0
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
    function category(kind) { return find(panel.contentItem,i=>i.objectName==="machinePrimaryCategory_"+kind); }
    function categorySelected(kind) {
        const b=category(kind);
        return !!b && b.selected && Qt.colorEqual(b.fillColor,"#F2BE4E")
            && Qt.colorEqual(b.foregroundColor,"#C74EC7") && Qt.colorEqual(b.activeBorderColor,"#C74EC7");
    }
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
    function seatType(item,action) {
        // OnDemand panels require actual compositor seat focus; QTest alone
        // does not assign Wayland keyboard focus, especially with test actors.
        h.reveal(item);
        const p=item.mapToItem(panel.contentItem,item.width/2,item.height/2);
        const x=Math.round(panel.screen.width-panel.width-panel.margins.right+p.x);
        const y=Math.round(panel.margins.top+p.y);
        h.seatInputDone=false;
        seatInput.exec(["/usr/bin/python3","-B",Quickshell.shellPath("tests/time/clock_login_private_pointer.py"),String(x),String(y),String(panel.screen.width),String(panel.screen.height),action]);
    }
    function armRepeatFailure(kind) {
        h.repeatFailureArmed=false;
        repeatArm.exec(["/usr/bin/python3","-B","-I","-c","import os,pathlib,sys; p=pathlib.Path(os.environ['PA_TIMEW_REPEAT_ROOT']); assert pathlib.Path(os.environ['XDG_DATA_HOME'])==p/'data' and sys.argv[1] in ('capture','stored'); (p/'repeat-fail-once').write_text(sys.argv[1])",kind]);
    }
    function repeatButton(name) { return find(panel.contentItem,i=>i.objectName===name); }
    function repeatGlyph(button) { return find(button,i=>i.objectName==="repeatLoadingOuroborosArtwork"); }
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
            if (++h.ticks>205) { h.check(false,"deadline"); return; }
            if ((h.stage < 13 || (h.stage >= 60 && h.stage < 180)) && !h.check(!panel.machineAutoRestoreBusy && !panel.machineAutoRestoreResult,"implicit restore dispatched")) return;
            switch (h.stage) {
            case 0:
                panel.toggle(); h.stage++; return;
            case 1:
                if (!h.mode("machine") || !h.click(h.mode("machine"))) return;
                h.stage=75; return;
            case 75: {
                // Pointer over each actual navigation button, selected Machine
                // retains its magenta identity while the others use orange.
                const ids=["clock","calc","tools","planned","settings","machine"];
                if(h.linger>=ids.length){h.linger=0;h.stage=60;return;}
                const target=h.mode(ids[h.linger]);
                if(!target)return;
                pointer.mouseMove(target,target.width/2,target.height/2,20,Qt.NoButton,Qt.NoModifier);
                h.stage=76;return;
            }
            case 76: {
                const ids=["clock","calc","tools","planned","settings","machine"];
                const target=h.mode(ids[h.linger]);
                if(!h.check(target.hovered && Qt.colorEqual(target.color,"#F2BE4E")
                            && Qt.colorEqual(target.primaryColor,target.selected?"#C74EC7":"#ED981A")
                            && Qt.colorEqual(target.perimeterGlowColor,target.selected?"#C74EC7":"#ED981A"),
                            "canonical actual mode hover: "+ids[h.linger]))return;
                h.linger++;h.stage=75;return;
            }
            case 60: {
                if (!h.check(!h.find(panel.contentItem,i=>i.text==="MARK // READY TO CAPTURE")
                             && !h.find(panel.contentItem,i=>i.text==="READY // SAVE DESKTOP")
                             && !h.find(panel.contentItem,i=>i.text==="BRAVE // TAB COUNT PREVIEW")
                             && !!h.button("EXCLUDE"),"quiet actual capture page; controls remain")) return;
                const soul=h.find(panel.contentItem,i=>i.objectName==="managedHeaderSoul");
                if (!soul) return;
                if(!h.check(h.click(soul),"actual Soul header pointer"))return;
                h.stage=61;return;
            }
            case 61: {
                const popup=h.find(panel.contentItem,i=>i.objectName==="managedSoulInformation");
                if(!popup)return;
                if(!h.check(!!h.find(popup,i=>typeof i.text==="string" && i.text.includes("Monitors, Workspaces and Windows read the current layout")
                         && i.text.includes("Managed Brave tab restoration requires a separate managed session capture")
                         && i.text.includes("Ordinary Save and manual tab counts do not record tabs")),"actual Soul help content"))return;
                const close=h.find(popup,i=>i.objectName==="soulPopupClose");
                if(!h.check(h.click(close),"actual Soul Close"))return;
                const mode=h.mode("machine");
                pointer.mouseMove(mode,mode.width/2,mode.height/2,0,Qt.NoButton,Qt.NoModifier);
                panel.toggle(); h.stage=69;return;
            }
            case 69:
                if(!h.check(!panel.menuOpen,"help phase closed"))return;
                panel.toggle(); h.stage=62;return;
            case 62: {
                const b=h.button("EXCLUDE");if(!b)return;
                h.reveal(b);
                if(!h.check(h.click(b),"actual Exclude pointer"))return;
                h.stage=63;return;
            }
            case 63: {
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineCustomOpen && !h.find(panel.contentItem,i=>i.text==="CHOOSE ITEMS // ORIGINAL WINDOW POSITIONS RETAINED")
                            && !!h.button("REFRESH CAPTURE"),"Customize controls without generic text"))return;
                const b=h.button("EXCLUDE // ON");if(!b)return;
                h.reveal(b);if(!h.check(h.click(b),"close Customize"))return;
                console.info("TIMEW_CAPTURE_SOUL_HELP_NATIVE_PASS");h.stage=2;return;
            }
            case 2: {
                if (!h.check(panel.menuOpen && panel.selectedMode==="machine","actual Machine mode")) return;
                if(!h.check(!h.button("ADVANCED") && !h.button("ADVANCED // CLOSE")
                            && !h.button("CAPTURE PREVIEW // LEGACY V1")
                            && !h.button("SAVE V1 METADATA") && !h.button("TIME ONLY")
                            && !h.find(panel.contentItem,i=>i.placeholderText==="NAME THIS MOMENT")
                            && !h.find(panel.contentItem,i=>i.text==="BRAVE // TAB COUNT PREVIEW"),
                            "main capture no Advanced or diagnostic-only controls"))return;
                const time=h.find(panel.contentItem,i=>i.objectName==="machineAdvancedTimeSummary");
                const name=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");
                if(!h.check((panel.screen.height>1000 ? panel.frameWidth>=600 : panel.frameWidth<500)
                            && !!time && !!name && time.height>0 && time.parent===name.parent
                            && time.y+time.height<=name.y
                            && !!h.find(time,i=>i.text==="WINDOW INSTANCE // ELAPSED")
                            && !!h.find(time,i=>i.text==="STOPWATCH // READY")
                            && !!h.find(time,i=>i.text==="TIMERS // 0 ACTIVE"),
                            "actual timer/stopwatch summary entirely above checkpoint input"))return;
                console.info("TIMEW_ADVANCED_TIME_SUMMARY_NATIVE_PASS");
                const row=h.find(time,i=>i.objectName==="machinePrimaryCategoryRow");
                const activity=h.find(time,i=>i.objectName==="machineActivityRow");
                const divider=h.find(time,i=>i.objectName==="machineCheckpointDivider");
                const save=h.find(panel.contentItem,i=>i.objectName==="machineSaveButton");
                if(!h.check(!!row && !!activity && !!divider && row.parent===time
                            && activity.y+activity.height<=row.y && row.y+row.height<=divider.y
                            && divider.y+divider.height<=time.height
                            && !!save && save.compactIconOnly && save.actionCaption==="Save Desktop"
                            && !h.button("PREVIEW") && !h.button("MARK NOW")
                            && !h.find(panel.contentItem,i=>i.placeholderText==="NAME MOMENT // OPTIONAL")
                            && !panel.machinePrimaryPreviewOpen
                            && ["outputs","workspaces","windows"].every(k=>h.category(k)?.available&&!h.category(k).selected),
                            "three persistent categories beneath stopwatch and above divider/name; one Save only"))return;
                const mon=h.category("outputs");h.reveal(mon);
                if(!h.check(h.click(mon),"actual Monitors read-only pointer"))return;
                h.stage=65;return;
            }
            case 65:
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(!!panel.machineCustomReview && panel.machineCustomReview.read_only
                            && !!h.find(panel.contentItem,i=>i.objectName==="machinePrimaryPreviewCounts")
                            && h.categorySelected("outputs") && panel.machineCustomInspectKind==="outputs"
                            && panel.machineCustomValidation.status==="ready" && Object.keys(panel.machineCustomExcluded).length===0,
                            "Monitors opens honest complete read-only inspection; yellow selected face"))return;
                const refresh=h.repeatButton("machineRefreshCapture");
                if(!h.check(panel.machineCaptureReadLifecycle.phase==="success"
                    && h.repeatGlyph(refresh)?.filledTailCount===6,"actual initial capture confirmed"))return;
                h.captureReadGeneration=panel.machineCaptureReadLifecycle.generation;
                h.armRepeatFailure("capture");h.stage=83;return;
            case 83: {
                if(!h.repeatFailureArmed)return;
                const refresh=h.repeatButton("machineRefreshCapture");h.reveal(refresh);
                if(!h.check(h.click(refresh)&&panel.machineSaveBridgeBusy
                    && panel.machineCaptureReadLifecycle.phase==="running"
                    && panel.machineCaptureReadLifecycle.generation===h.captureReadGeneration+1
                    && !refresh.available&&h.repeatGlyph(refresh)?.filledTailCount===0,"actual refresh capture running, no guessed progress"))return;
                h.stage=84;return;
            }
            case 84: {
                if(panel.machineSaveBridgeBusy)return;
                const refresh=h.repeatButton("machineRefreshCapture");
                if(!h.check(panel.machineCaptureReadLifecycle.phase==="failure"
                    && panel.machineCustomReview===null&&panel.machineSaveBridgeStatus==="CUSTOMIZE CAPTURE UNAVAILABLE"
                    && h.repeatGlyph(refresh)?.filledTailCount===0&&refresh.available,"valid read output but failed exit refused"))return;
                h.reveal(refresh);
                if(!h.check(h.click(refresh)&&panel.machineCaptureReadLifecycle.phase==="running","actual capture retry"))return;
                h.stage=85;return;
            }
            case 85: {
                if(panel.machineSaveBridgeBusy)return;
                const refresh=h.repeatButton("machineRefreshCapture");
                if(!h.check(panel.machineCaptureReadLifecycle.phase==="success"
                    && panel.machineCustomReview?.read_only&&h.repeatGlyph(refresh)?.filledTailCount===6
                    && h.categorySelected("outputs"),"actual capture recovery and selected category retained"))return;
                console.info("TIMEW_CAPTURE_REPEAT_NATIVE_PASS");
                h.categoryReview=panel.machineCustomReview;
                const workspace=h.category("workspaces");h.reveal(workspace);
                if(!h.check(h.click(workspace) && !panel.machineSaveBridgeBusy,"Workspaces changes existing read-only view, not a new request"))return;
                h.stage=80;return;
            }
            case 80:
                if(!h.check(h.categorySelected("workspaces") && panel.machineCustomReview===h.categoryReview
                            && panel.machineCustomInspectKind==="workspaces" && !h.category("outputs").selected,
                            "Workspaces selected yellow and shared capture identity retained"))return;
                if(!h.check(h.click(h.category("windows"))&&!panel.machineSaveBridgeBusy,"Windows reuses exact capture"))return;
                h.stage=81;return;
            case 81:
                if(!h.check(h.categorySelected("windows") && panel.machineCustomReview===h.categoryReview
                            && panel.machineCustomInspectKind==="windows" && !h.category("workspaces").selected,
                            "Windows selected yellow and no duplicate inspect"))return;
                console.info("TIMEW_PRIMARY_CATEGORY_NATIVE_PASS");
                const ex=h.find(panel.contentItem,i=>i.objectName==="machineExcludeButton");h.reveal(ex);
                if(!h.check(ex.redActionFace && !ex.destructive && Qt.colorEqual(ex.accentColor,"#D16041")
                            && !ex.selected && h.click(ex),"explicit red, non-destructive Exclude enable"))return;
                h.stage=66;return;
            case 66: {
                if(!panel.machineCustomOpen)return;
                const ex=h.find(panel.contentItem,i=>i.objectName==="machineExcludeButton");
                if(!h.check(ex.selected && Qt.colorEqual(ex.fillColor,ex.selectedFillColor)
                            && Qt.colorEqual(ex.selectedFillColor,"#1B0623"),"selected red rim and dark face"))return;
                const mon=h.button("MONITORS");if(!mon)return;
                h.reveal(mon);if(!h.check(h.click(mon),"actual Monitors category"))return;
                const item=h.button("EXCLUDE ITEM");if(!item)return;
                h.reveal(item);if(!h.check(h.click(item),"actual exclude selected monitor"))return;
                h.stage=67;return;
            }
            case 67: {
                if(!h.check(Object.keys(panel.machineCustomExcluded).length===1
                            && panel.machineCustomValidation.status!=="ready"
                            && !h.find(panel.contentItem,i=>i.objectName==="machineSaveButton").available,
                            "invalid exclusion cannot save"))return;
                const ex=h.find(panel.contentItem,i=>i.objectName==="machineExcludeButton");
                h.reveal(ex);if(!h.check(h.click(ex),"actual Exclude disable"))return;
                h.stage=68;return;
            }
            case 68:
                if(!h.check(!panel.machineCustomOpen && Object.keys(panel.machineCustomExcluded).length===0,
                            "disabling exclusions restores entire capture"))return;
                const mon=h.category("outputs");h.reveal(mon);
                if(!h.check(h.categorySelected("outputs") && h.click(mon),"click selected category to close read-only detail"))return;
                h.stage=74;return;
            case 74: {
                if(!h.check(!panel.machinePrimaryPreviewOpen
                            && !!h.find(panel.contentItem,i=>i.objectName==="machinePrimaryCategoryRow")
                            && ["outputs","workspaces","windows"].every(k=>h.category(k)?.available&&!h.category(k).selected)
                            && !h.find(panel.contentItem,i=>i.objectName==="machinePrimaryPreviewCounts"),
                            "category details close while all three primary controls persist"))return;
                panel.toggle(); h.stage=3; return;
            }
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
                if (!h.storedRepeatTested) {
                    const refresh=h.repeatButton("machineRefreshStored");h.reveal(refresh);
                    if(!h.check(panel.machineStoredReadLifecycle.phase==="success"
                        && h.repeatGlyph(refresh)?.filledTailCount===6,"actual initial stored list confirmed"))return;
                    h.storedRepeatId=panel.machineSavedItem.id;h.storedReadGeneration=panel.machineStoredReadLifecycle.generation;
                    h.armRepeatFailure("stored");h.stage=86;return;
                }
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
                const manual=h.find(panel.contentItem,i=>i.objectName==="machineBraveTabInput");
                const baseline=h.find(panel.contentItem,i=>i.objectName==="machineComparisonBaselineButton");
                if(!h.check(!!manual && !!baseline && baseline.available,"actual moved Details diagnostics"))return;
                h.reveal(manual);
                if(!h.check(h.click(manual),"actual diagnostic input pointer"))return;
                manual.insert(0,"2 // 5 // 6");manual.textEdited();
                if(!h.check(panel.machineBraveTabCountsPreview.join(",")==="2,5,6","actual unlinked counts parser"))return;
                h.reveal(baseline);
                if(!h.check(h.click(baseline),"actual comparison-only current-layout read"))return;
                h.stage=73;return;
            case 73: {
                if(panel.machineCaptureBusy)return;
                if(!h.check(!!panel.machineCapturePreview && panel.machineCapturePreview.preview_only
                            && !panel.machineSaveBridgeBusy && panel.machineSavedCheckpoints.length===1,
                            "diagnostic capture is read-only; no new save"))return;
                const b=h.button("SAVED METADATA");
                if (!b) return;
                if (!h.check(b.openArtworkEnabled && b.actionCaption==="Open Saved Metadata","key artwork and semantic caption")) return;
                h.reveal(b);
                if (!h.check(h.click(b),"actual Saved Metadata pointer")) return;
                h.stage=7; return;
            }
            case 86: {
                if(!h.repeatFailureArmed)return;
                const refresh=h.repeatButton("machineRefreshStored");h.reveal(refresh);
                if(!h.check(h.click(refresh)&&panel.machineStoreBusy&&panel.machineStoredReadLifecycle.phase==="running"
                    && panel.machineStoredReadLifecycle.generation===h.storedReadGeneration+1
                    && !refresh.available&&h.repeatGlyph(refresh)?.filledTailCount===0,"actual stored refresh running, no guessed progress"))return;
                h.stage=87;return;
            }
            case 87: {
                if(panel.machineStoreBusy||panel.machineSaveBridgeBusy)return;
                const refresh=h.repeatButton("machineRefreshStored");
                if(!h.check(panel.machineStoredReadLifecycle.phase==="failure"&&panel.machineStoreStatus==="STORAGE UNAVAILABLE"
                    && panel.machineSavedItem?.id===h.storedRepeatId&&h.repeatGlyph(refresh)?.filledTailCount===0&&refresh.available,
                    "failed stored exit retains exact prior selected record"))return;
                h.reveal(refresh);
                if(!h.check(h.click(refresh)&&panel.machineStoredReadLifecycle.phase==="running","actual stored retry"))return;
                h.stage=88;return;
            }
            case 88: {
                if(panel.machineStoreBusy||panel.machineSaveBridgeBusy)return;
                const refresh=h.repeatButton("machineRefreshStored");
                if(!h.check(panel.machineStoredReadLifecycle.phase==="success"&&panel.machineSavedItem?.id===h.storedRepeatId
                    && h.repeatGlyph(refresh)?.filledTailCount===6,"stored read recovers exact record"))return;
                console.info("TIMEW_STORED_REPEAT_NATIVE_PASS");h.storedRepeatTested=true;h.stage=6;return;
            }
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
                panel.machineStoredViewOpen=false; h.linger=0; h.stage=18; return;
            case 18: {
                if(++h.linger<5)return;
                const n=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");
                if(!n)return;h.reveal(n);
                if(!h.check(h.click(n),"actual single optional name field pointer"))return;
                h.stage=181;return;
            }
            case 181: {
                const n=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");
                h.seatType(n,"name");
                h.stage=182;return;
            }
            case 182: {
                const n=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");
                const s=h.find(panel.contentItem,i=>i.objectName==="machineSaveButton");
                if(!s || !s.available || !h.seatInputDone)return;
                if(!h.check(n.text==="n" && panel.machineCheckpointDraft===n.text,"single real named Save draft, not another Mark: "+JSON.stringify([n.text,panel.machineCheckpointDraft,n.activeFocus])))return;
                h.namedLabel=n.text;h.reveal(s);
                if(!h.check(h.click(s),"actual Save icon pointer"))return;
                h.stage=19;return;
            }
            case 19: {
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineSaveBridgeStatus.startsWith("SAVED + VERIFIED")
                            && panel.machineSavedCheckpoints.length===2
                            && panel.machineSavedCheckpoints[0].label===h.namedLabel
                            && panel.machineSavedCheckpoints[0].counts.windows===2
                            && ["outputs","workspaces","windows"].every(k=>h.category(k)?.available&&!h.category(k).selected),
                            "one named full verified checkpoint includes both actual windows; categories persist after Save"))return;
                console.info("TIMEW_PRIMARY_SAVE_NATIVE_PASS");
                const n=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");h.reveal(n);
                if(!h.check(h.click(n),"actual name field re-entry"))return;
                h.seatType(n,"clear");h.stage=183;return;
            }
            case 183: {
                if(!h.seatInputDone)return;
                const n=h.find(panel.contentItem,i=>i.objectName==="machineSaveNameInput");
                if(!h.check(n.text==="" && panel.machineCheckpointDraft==="","actual cleared optional name"))return;
                h.linger=0;h.stage=20;return;
            }
            case 20: {
                if(++h.linger<5)return;
                const ex=h.find(panel.contentItem,i=>i.objectName==="machineExcludeButton");
                if(!ex || !ex.available)return;
                h.reveal(ex);if(!h.check(h.click(ex),"actual Exclude for selected Save"))return;
                h.stage=21;return;
            }
            case 21: {
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(!!panel.machineCustomReview && panel.machineCustomReview.windows.length===2,
                            "two actual independent disposable windows captured"))return;
                const windows=h.button("WINDOWS");if(!windows)return;
                h.reveal(windows);if(!h.check(h.click(windows),"actual Windows category"))return;
                const ex=h.button("EXCLUDE ITEM");if(!ex)return;
                h.reveal(ex);if(!h.check(h.click(ex),"exclude one exact captured window"))return;
                h.stage=22;return;
            }
            case 22: {
                const save=h.find(panel.contentItem,i=>i.objectName==="machineSaveButton");
                if(!h.check(panel.machineCustomValidation.status==="ready"
                            && panel.machineCustomValidation.included.windows===1 && save.available,
                            "only one exact window included, primary Save remains available"))return;
                h.reveal(save);if(!h.check(h.click(save),"actual same Save icon for selected capture"))return;
                h.stage=23;return;
            }
            case 23:
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineSaveBridgeStatus.startsWith("SAVED + VERIFIED")
                            && panel.machineSavedCheckpoints.length===3
                            && panel.machineSavedCheckpoints[0].counts.windows===1
                            && panel.machineSavedCheckpoints[0].label==="DESKTOP CHECKPOINT"
                            && panel.machineCheckpointDraft==="",
                            "verified saved subset includes exactly one window"))return;
                console.info("TIMEW_SELECTED_SAVE_NATIVE_PASS");
                console.info("TIMEW_PASSIVE_OPEN_NATIVE_PASS"); Qt.quit(); return;
            }
        }
    }
}
