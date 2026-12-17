import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/appcontrol"

ShellRoot {
    id: smoke
    readonly property bool armed: Quickshell.env("POST_APOLLO_SYSTEM_PIN_SMOKE") === "CI_DISPOSABLE_ONLY"
    property int phase: 0
    property int folderStage: 0
    property int ticks: 0
    property real fixedY: 0
    property real actionY: 0
    property real compactMetricY: 0
    property real compactScrollY: 0
    property real compactScrollHeight: 0
    property real compactScrollPosition: 0
    property bool done: false

    QtObject {
        id: fakeController
        property string savedSystemWatchSourceId: ""
        property string savedSystemWatchBoxId: ""
        property bool systemRebootArmed: false
        property int calls: 0
        property var record: ({id:"memory:test", category:"MEMORY", usage:70, metric:"22 / 32 GiB",
            role:"ACTIVE RAM ALLOCATION", secondary:"22 GiB / 32 GiB", detail:"AVAILABLE 10 GiB",
            contributorNote:"Synthetic contributors", canDisconnect:false, canReconnect:false, canReboot:true})
        property var rows: Array.from({length:24}, (_,i)=>i===0
            ? {name:"ChatGPT",comm:"ChatGPT",args:"/usr/lib/chatgpt/ChatGPT --type=renderer --private-value=discarded",pid:1000,ppid:1001,startTicks:12,valueText:"12.5 MiB RSS",killable:false}
            : i===1 ? {name:"ChatGPT",comm:"ChatGPT",args:"/usr/lib/chatgpt/ChatGPT",pid:1001,ppid:999,startTicks:10,valueText:"12 MiB",killable:false}
            : {name:"synthetic " + i,pid:1000+i,valueText:"12 MiB",killable:false})
        property double testGraphClock: Date.now()
        readonly property var memoryProcessGraph: rows.map(row => Object.assign({cpuParsedAtMs:testGraphClock}, row))
        property var mockGotoWindows: []
        property int mockFocused: 0
        property bool mockHelper: false
        property bool mockHelperValid: true
        function memoryAppRootFor(entry, rows) {
            return mockHelper && mockHelperValid && entry.pid === 1000 ? rows[1] : null;
        }
        function memoryWindowsFor(entry) {
            return entry.pid === (mockHelper ? 1001 : 1000) ? mockGotoWindows : [];
        }
        function focusMemoryWindow(entry, id, rows, appOwner) {
            const owner = appOwner ? memoryAppRootFor(entry,rows) : entry;
            if (!owner || (appOwner && owner.pid !== appOwner.pid)
                || !memoryWindowsFor(owner).some(window => window.id === id)) return false;
            mockFocused=id;
            return true;
        }
        function selectedResultIsSystemComponent() { return true; }
        function selectedResult() { return record; }
        function favoriteSourceItem(entry) { return entry; }
        function systemAccent(entry) {
            return entry.category === "MEMORY" ? "#de45c8"
                : entry.category === "CPU" ? "#ff931e" : "#ffffff";
        }
        function isMonitorBoxFavorite(entry, box) { return false; }
        function toggleMonitorBoxFavorite(entry, box) { calls++; }
        function systemRateMetricParts(entry) { return []; }
        function systemIconFor(entry) { return "M"; }
        function systemComponentWarning(entry) { return "TEST ONLY"; }
        function runSystemComponentAction(entry, action) { calls++; }
        function contributorRows(entry) { return rows; }
        property var systemContributorTermGate: fakeGate
        function beginSystemContributorTermReview(entry) {
            if (fakeGate.pending || entry.startTicks !== 42 || entry.comm !== "fixture process")
                return {receipt: null, message: "STALE // NO ACTION"};
            fakeGate.pending = {pid:entry.pid, startTicks:entry.startTicks, name:entry.comm};
            fakeGate.feedback = "REVIEW ONLY";
            return {receipt: fakeGate.pending, message: fakeGate.feedback};
        }
        function confirmSystemContributorTerm(receipt) {
            if (fakeGate.pending !== receipt || !receipt) return false;
            calls++;
            fakeGate.pending = null;
            fakeGate.feedback = "FIXTURE DISPATCH";
            return true;
        }
        function cancelSystemContributorTerm(receipt) {
            if (fakeGate.pending !== receipt || !receipt) return false;
            fakeGate.pending = null;
            fakeGate.feedback = "CANCELLED";
            return true;
        }
    }
    QtObject {
        id: fakeGate
        property var pending: null
        property bool busy: false
        property string feedback: ""
    }
    Window {
        id: win
        visible: smoke.armed
        width: 390
        height: 450
        // The Loader is the direct sibling in this fixture. In production
        // SystemMonitorView itself is the direct sibling of the crevice.
        Item {
            id: selectedMonitorIdentity
            y: 12
            height: 74
            Text {
                id: selectedMonitorIdentityRole
                y: 59
                font.pixelSize: 9
                text: "ACTIVE RAM ALLOCATION + CACHE"
            }
        }
        Item {
            id: crevice
            anchors.right: parent.right
            anchors.rightMargin: 12
            width: 26
            height: width
            y: Math.max(selectedMonitorIdentity.y, Math.min(systemMonitorBody.y - height,
                selectedMonitorIdentity.y + selectedMonitorIdentityRole.y
                + (selectedMonitorIdentityRole.height - height) / 2))
            visible: smoke.phase >= 7
        }
        Loader {
            id: systemMonitorBody
            anchors.fill: parent
            anchors.topMargin: crevice.visible ? selectedMonitorIdentity.y + selectedMonitorIdentity.height + 5 : 0
            active: smoke.armed
            sourceComponent: SystemMonitorView {
                pinnedInstrument: true
                soulButtonMount: crevice.visible ? crevice : null
                soulOverlayHost: crevice.visible ? win.contentItem : null
                psuTelemetry: null
                psuActive: true
                controller: fakeController
            }
        }
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function findVisibleText(item, name, text) {
        if (!item) return null;
        if (item.objectName === name && item.visible && String(item.text).includes(text)) return item;
        for (const child of item.children || []) {
            const found = findVisibleText(child,name,text);
            if (found) return found;
        }
        return null;
    }
    function countNamed(item, name) {
        if (!item) return 0;
        let count = item.objectName === name ? 1 : 0;
        for (const child of item.children || []) count += countNamed(child, name);
        return count;
    }
    function check(ok, reason) {
        if (!ok) {
            done = true;
            console.error("SYSTEM_PIN_NATIVE_FAIL // " + reason);
            Qt.quit();
        }
        return ok;
    }
    Timer {
        interval: 120
        repeat: true
        running: smoke.armed && !smoke.done
        onTriggered: {
            if (++smoke.ticks > 60) { smoke.check(false,"timeout"); return; }
            const view = systemMonitorBody.item;
            if (!view || view.height <= 0) return;
            const fixed = smoke.find(view,"systemMonitorFixedInstrument");
            const actions = smoke.find(view,"systemMonitorFixedActions");
            const scroll = smoke.find(view,"systemMonitorContributorScroll");
            if (!fixed || !actions || !scroll || scroll.contentHeight <= 0) return;
            if (smoke.phase === 0) {
                const combined = smoke.find(view, "systemMonitorCombinedMemory");
                const available = smoke.find(view, "systemMonitorAvailableMemory");
                const used = smoke.find(view, "systemMonitorUsedMemory");
                if (!smoke.check(combined && combined.visible && available && used
                    && available.text.includes("AVAILABLE ") && available.text.includes('<font color="#ffffff">GiB</font>') && used.plainValue === "22 GiB / 32 GiB" && used.text.includes('<font color="#ffffff">/</font>')
                    && available.x < used.x && used.x + used.width <= combined.width + 1,
                    "combined available-first memory row")) return;
                const value = smoke.find(view, "systemMonitorMetricValue");
                const divider = smoke.find(view, "systemMonitorMemoryDivider");
                if (!smoke.check(value && divider
                    && [value, available, used, divider].every(item => String(item.haloColor) === String(view.accent))
                    && [value, available, used].every(item => String(item.color) === String(view.accent)),
                    "Memory digits and white syntax carry the section glow")) return;
                if (!smoke.check(scroll.height > 50 && scroll.contentHeight > scroll.height && scroll.interactive,
                    "contributor viewport " + scroll.height + "/" + scroll.contentHeight)) return;
                const folder = smoke.find(scroll,"systemMonitorMemoryFolder");
                if (!smoke.check(folder && folder.visible && folder.label.includes("2 LISTED"),
                    "collapsed ChatGPT folder")) return;
                if (smoke.folderStage === 0) {
                    if (!smoke.check(scroll.count === fakeController.rows.length - 1
                        && view.expandedMemoryFolder === "", "collapsed contributor count")) return;
                    folder.leftClicked(null);
                    smoke.folderStage++;
                    return;
                }
                if (smoke.folderStage === 1) {
                    const roleLabel = smoke.findVisibleText(scroll,"systemMonitorContributorLabel",
                        'ChatGPT <font color="#ffffff">//</font> RENDERER');
                    const rolePid = smoke.findVisibleText(scroll,"systemMonitorContributorRolePid", 'PID</font> <font color="#ffffff">1000</font>');
                    const amount = smoke.findVisibleText(scroll, "systemMonitorContributorMemoryAmount", '<font color="#ffffff">.</font>');
                    if (!smoke.check(amount && amount.text.includes('<font color="#ffffff">MiB</font>')
                        && amount.text.includes("RSS</font>") && roleLabel && rolePid && folder.selected
                        && scroll.count === fakeController.rows.length + 1,
                        "expanded role label and collision-safe PID")) return;
                    const entry = {pid:1000,startTicks:12,comm:fakeController.rows[0].comm};
                    view.openMemoryDestination(entry);
                    if (!smoke.check(view.memoryGotoFeedback.includes("UNAVAILABLE") && !fakeController.mockFocused,
                            "Go To unavailable without a window")) return;
                    fakeController.mockGotoWindows = [{id:3000}];
                    view.openMemoryDestination(entry);
                    if (!smoke.check(fakeController.mockFocused === 3000,"Go To verified single owner")) return;
                    fakeController.mockGotoWindows = [{id:3001},{id:3002}];
                    view.openMemoryDestination(entry);
                    if (!smoke.check(view.memoryWindowPickerVisible && fakeController.mockFocused === 3000,
                            "several windows show picker without focusing")) return;
                    view.selectMemoryWindow(3002);
                    if (!smoke.check(fakeController.mockFocused === 3002,"explicit picker choice routes exact ID")) return;
                    fakeController.mockHelper = true;
                    view.openMemoryDestination(entry);
                    if (!smoke.check(view.memoryWindowPickerVisible && fakeController.mockFocused === 3002,
                            "verified helper offers app-window picker without focusing")) return;
                    fakeController.mockHelperValid = false;
                    view.selectMemoryWindow(3001);
                    if (!smoke.check(fakeController.mockFocused === 3002 && view.memoryGotoFeedback.includes("CHANGED"),
                            "picker refuses a helper after lineage is lost")) return;
                    fakeController.mockHelperValid = true;
                    fakeController.mockGotoWindows = [{id:3003}];
                    view.openMemoryDestination(entry);
                    if (!smoke.check(fakeController.mockFocused === 3003 && view.memoryGotoFeedback.includes("APP WINDOW"),
                            "verified single helper app window is explicitly labeled")) return;
                    folder.leftClicked(null);
                    smoke.folderStage++;
                    return;
                }
                if (!smoke.check(!folder.selected && scroll.count === fakeController.rows.length - 1,
                    "second click collapses folder")) return;
                const delegates = smoke.countNamed(scroll, "systemMonitorContributorRow");
                if (!smoke.check(delegates > 0 && delegates < fakeController.rows.length,
                    "bounded delegates " + delegates + "/" + fakeController.rows.length)) return;
                smoke.fixedY = fixed.mapToItem(view,0,0).y;
                smoke.actionY = actions.mapToItem(view,0,0).y;
                scroll.contentY = 150;
                smoke.phase++;
                return;
            }
            if (smoke.phase === 1) {
                if (!smoke.check(scroll.contentY > 0 && fixed.mapToItem(view,0,0).y === smoke.fixedY
                    && actions.mapToItem(view,0,0).y === smoke.actionY, "fixed positions changed")) return;
                fakeController.record = Object.assign({},fakeController.record,{usage:75});
                smoke.phase++;
                return;
            }
            if (smoke.phase === 2) {
                if (!smoke.check(scroll.contentY > 0,"same identity refresh reset")) return;
                fakeController.record = Object.assign({},fakeController.record,{id:"memory:next"});
                smoke.phase++;
                return;
            }
            if (smoke.phase === 3) {
                if (!smoke.check(scroll.atYBeginning && fakeController.calls === 0,"source reset or unintended action y=" + scroll.contentY + " origin=" + scroll.originY)) return;
                view.pinnedInstrument = false;
                smoke.phase++;
                return;
            }
            if (smoke.phase <= 6) {
                if (!smoke.check(!smoke.find(view, "systemMonitorCombinedMemory").visible, "legacy memory layout changed")) return;
                // Materialize the last row before checking native ListView extent.
                scroll.positionViewAtEnd();
                scroll.forceLayout();
                if (!smoke.check(!scroll.interactive && Math.abs(scroll.height-scroll.contentHeight)<1,
                    "legacy full-height flow")) return;
            }
            if (smoke.phase === 4) {
                view.beginContributorReview({pid:2000, startTicks:41, comm:"fixture process"});
                if (!smoke.check(!fakeGate.pending && fakeController.calls === 0, "stale identity passed")) return;
                view.beginContributorReview({pid:2000, startTicks:42, comm:"fixture process"});
                if (!smoke.check(fakeGate.pending && fakeController.calls === 0, "click dispatched before confirm")) return;
                view.psuActive = false;
                if (!smoke.check(!fakeGate.pending && fakeController.calls === 0, "close did not cancel")) return;
                view.psuActive = true;
                view.beginContributorReview({pid:2000, startTicks:42, comm:"fixture process"});
                const confirm = smoke.find(view, "systemContributorTermConfirm");
                if (!smoke.check(confirm && confirm.visible, "confirm button missing")) return;
                confirm.triggered(null);
                confirm.triggered(null);
                if (!smoke.check(!fakeGate.pending && fakeController.calls === 1, "confirm not exactly once")) return;
                smoke.phase++;
                return;
            }
            const soul = smoke.find(win.contentItem,"systemMonitorSoulButton");
            const metric = smoke.find(view,"systemMonitorMetricBox");
            if (smoke.phase === 5) {
                if (!smoke.check(view.contributorTermFeedback === "FIXTURE DISPATCH", "result not visible")) return;
                if (!smoke.check(soul && metric && soul.visible && soul.y+soul.height <= metric.mapToItem(view,0,0).y,
                    "App Control Soul button must stay above the metric box")) return;
                soul.leftClicked(null);
                smoke.phase++;
                return;
            }
            if (smoke.phase === 6) {
                const popup = smoke.find(view,"systemMonitorSoulPopup");
                if (!smoke.check(popup && popup.visible && popup.title.includes("MEMORY")
                    && popup.mapToItem(view,0,popup.height).y <= metric.mapToItem(view,0,0).y,
                    "App Control Soul contents/clearance")) return;
                soul.dismissInformation();
                view.pinnedInstrument = true;
                win.width = 236;
                smoke.phase++;
                return;
            }
            if (smoke.phase === 7) {
                const divider = smoke.find(view,"systemMonitorMemoryDivider");
                if (!smoke.check(divider && divider.visible && divider.text.includes("#ffffff")
                    && String(divider.haloColor) !== String(divider.color),
                    "white slash must have a different halo")) return;
                if (!smoke.check(soul.parent === crevice
                    && Math.abs(soul.mapToItem(win.contentItem,0,soul.height/2).y
                        - selectedMonitorIdentityRole.mapToItem(win.contentItem,0,selectedMonitorIdentityRole.height/2).y) < 1,
                    "compact Soul centers on the last System caption")) return;
                smoke.compactMetricY=metric.mapToItem(win.contentItem,0,0).y;
                smoke.compactScrollY=scroll.mapToItem(win.contentItem,0,0).y;
                smoke.compactScrollHeight=scroll.height;
                scroll.contentY=90;
                smoke.compactScrollPosition=scroll.contentY;
                soul.leftClicked(null);
                smoke.phase++;
                return;
            }
            if (smoke.phase === 8) {
                const popup = smoke.find(win.contentItem,"systemMonitorSoulPopup");
                if (!smoke.check(popup && popup.visible && popup.width <= win.width
                    && popup.mapToItem(win.contentItem,0,0).y >= soul.mapToItem(win.contentItem,0,soul.height).y
                    && popup.mapToItem(win.contentItem,0,popup.height).y <= win.height
                    && popup.mapToItem(win.contentItem,popup.width,0).x <= win.width
                    && popup.mapToItem(win.contentItem,0,0).y < smoke.compactMetricY + metric.height
                    && metric.mapToItem(win.contentItem,0,0).y === smoke.compactMetricY
                    && scroll.mapToItem(win.contentItem,0,0).y === smoke.compactScrollY
                    && scroll.height === smoke.compactScrollHeight
                    && scroll.contentY === smoke.compactScrollPosition,
                    "compact CPU++ Soul must overlay within bounds without affecting layout/scroll")) return;
                fakeController.record = Object.assign({},fakeController.record,{id:"cpu:next",category:"CPU"});
                smoke.phase++;
                return;
            }
            if (!smoke.check(!soul.pinned && !smoke.find(win.contentItem,"systemMonitorSoulPopup"), "target changed but pinned Soul remained")) return;
            const value = smoke.find(view, "systemMonitorMetricValue");
            if (smoke.phase === 9) {
                if (!smoke.check(value && String(value.color) === "#ff931e"
                    && String(value.haloColor) === "#ff931e", "CPU value uses orange")) return;
                fakeController.record = Object.assign({},fakeController.record,{id:"white:next",category:"OTHER"});
                smoke.phase++;
                return;
            }
            if (smoke.phase === 11) {
                const family=smoke.find(scroll,"systemMonitorMemoryFolder");
                if (!smoke.check(family && family.visible && family.label.includes("PARENT PID 2900")
                    && scroll.count === 1, "verified unfamiliar family starts collapsed")) return;
                family.leftClicked(null);
                smoke.phase++;
                return;
            }
            if (smoke.phase === 12) {
                if (!smoke.check(scroll.count === 4 && scroll.model[3].pid === 2902
                    && scroll.model[3]._memoryProcessDepth === 2 && fakeController.calls === 1,
                    "expanded grandchild maintains exact PID and depth with no action")) return;
                const family=smoke.find(scroll,"systemMonitorMemoryFolder");
                family.leftClicked(null);
                smoke.phase++;
                return;
            }
            if (smoke.phase === 13) {
                if (!smoke.check(scroll.count === 1, "generic family collapses")) return;
                console.log("SYSTEM_PIN_NATIVE_PASS");
                smoke.done = true;
                Qt.quit();
                return;
            }
            if (!smoke.check(value && String(value.color) === "#ffffff"
                && String(value.haloColor) === "#ffffff", "White instrument uses white rather than cyan glow")) return;
            const row=(pid,ppid,startTicks,name)=>({pid,ppid,startTicks,comm:name,name,
                user:"fixture",valueText:"12 MiB",killable:false});
            fakeController.testGraphClock = Date.now();
            fakeController.rows = [row(2902,2901,43,"helper"),row(2901,2900,42,"worker"),row(2900,91,41,"unfamiliar")];
            fakeController.record=Object.assign({},fakeController.record,{id:"memory:family",category:"MEMORY"});
            smoke.phase++;
        }
    }
    Component.onCompleted: if (!armed) Qt.quit()
}
