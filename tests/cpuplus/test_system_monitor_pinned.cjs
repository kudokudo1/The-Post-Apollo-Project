const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const read = p => fs.readFileSync(path.join(__dirname, "../..", p), "utf8");
const view = read("widgets/appcontrol/SystemMonitorView.qml");
const cpu = read("widgets/CpuPlusW.qml");
assert.match(view, /property bool pinnedInstrument: false/);
assert.match(view, /id: fixedInstrument[\s\S]*?UTILIZATION[\s\S]*?SYSTEM STATE[\s\S]*?SYSTEM CONTROL[\s\S]*?PROCESS \/ APP CONTRIBUTORS[\s\S]*?id: contributorScroll/);
assert.match(view,/readonly property real pinnedDetailsHeight:\s*Math.max\(0, height - fixedInstrument.height - spacing/);
assert.match(view,/id: psuDetailLoader[\s\S]*?systemMonitorBody.pinnedDetailsHeight/);
assert.match(view,/id: fixedInstrument\s*visible: systemMonitorBody.categoryName !== "PSU" \|\| systemMonitorBody.pinnedPsuInstrument/);
assert.match(view,/height: systemMonitorBody.pinnedInstrument \? systemMonitorBody.pinnedDetailsHeight\s*: systemMonitorBody.legacyViewportHeight >= 0[\s\S]*?Math.min\(contributorScroll.fullFlowHeight,[\s\S]*?: contributorScroll.fullFlowHeight/);
assert.match(view,/model: contributorModel/);
assert.match(view,/onRequestedRowsChanged: synchronizeRows\(\)/);
assert.match(view,/if\(holder.record!==row\) holder.record=row/);
assert.match(view, /interactive: systemMonitorBody.boundedContributorViewport && contentHeight > height/);
assert.match(view, /onContributorSourceIdChanged: \{\s*resetContributorScroll\(\);\s*closeContributorReview\(\);/);
assert.match(view, /controller.runSystemComponentAction\(\s*systemMonitorBody.currentComponent,\s*modelData.action/);
assert.match(view, /systemMonitorBody.beginContributorReview\(\s*contributorRow.modelData/);
assert.doesNotMatch(view, /\b(?:Process|Timer|execDetached|pkexec|sudo)\b\s*\{/);
assert.equal((cpu.match(/SystemMonitorView\s*\{/g)||[]).length,1);
assert.match(cpu, /SystemMonitorView\s*\{\s*id: systemMonitorBody\s*pinnedInstrument: true[\s\S]*?anchors.top: selectedMonitorIdentity.bottom/);
const scrollBlock = cpu.split("id: sharedInstrumentScroll")[1].split("anchors.left: parent.left")[0];
assert.match(scrollBlock, /visible: !\(cpuPlusWindow.selectedModeIndex === 6/);
assert.match(scrollBlock, /&& cpuPlusWindow.selectedModeIndex !== 3/);
for (const sub of ["TIME", "CONNECTIONS", "LOCATION"]) assert.ok(scrollBlock.includes('settingsSubMode === "' + sub + '"'));
assert.match(cpu, /height: visible \? \(showingSystem \? 74 : 122\) : 0/);
assert.match(view, /compactMemoryReading: pinnedInstrument && categoryName === "MEMORY"/);
assert.match(view, /id: combinedMemory[\s\S]*?id: availableMemory[\s\S]*?safeComponent.detail[\s\S]*?id: memoryDivider[\s\S]*?plainValue: " \/\/ "[\s\S]*?id: usedMemory[\s\S]*?safeComponent.secondary/);
assert.equal((view.match(/visible: !systemMonitorBody.compactMemoryReading/g)||[]).length,2);
console.log("CPU++ fixed system instruments / contributor scroll source PASS");

const owner = read("widgets/AppControlW.qml");
const adapter = read("widgets/cpuplus/CpuPlusMonitorHost.qml");
const term = owner.split("function beginSystemContributorTermReview(entry)")[1].split("\n    Timer {")[0];
assert.match(term, /gate\.prepare\(entry.pid, entry.startTicks, entry.comm, "end", 0\)/);
assert.match(term, /gate.pending === receipt && gate.confirm\(\)/);
assert.match(term, /gate.pending === receipt && gate.cancel\(\)/);
assert.doesNotMatch(term, /execDetached|sendSignal|identitySignalCommand/);
assert.match(adapter, /appControlWindow.beginSystemContributorTermReview\(entry\)/);
assert.match(adapter, /appControlWindow.confirmSystemContributorTerm\(receipt\)/);
assert.match(view, /onPsuActiveChanged: if \(!psuActive\) \{\s*closeContributorReview\(\);\s*memoryWindowPicker\.close\(\);\s*\}/);
assert.match(view, /objectName: "systemContributorTermConfirm"[\s\S]*?onTriggered:[\s\S]*?controller.confirmSystemContributorTerm/);

// Execute the production AppControl entrypoints twice against one test gate;
 // these represent AppControl and the CPU++ adapter's shared owner.
const gate = {
    pending: null, feedback: "", calls: 0,
    exactRow(pid, birth, comm) { return pid === 42 && birth === 123 && comm === "fixture"; },
    prepare(pid, birth, comm, kind) {
        assert.equal(kind, "end");
        if (this.pending || !this.exactRow(pid, birth, comm)) {
            this.feedback = "REFUSED";
            return false;
        }
        this.pending = Object.freeze({pid, startTicks: birth, name: comm});
        return true;
    },
    confirm() { this.calls++; this.pending = null; return true; },
    cancel() { this.pending = null; return true; }
};
const actual = "function beginSystemContributorTermReview(entry)" + term;
const invoke = new Function("systemContributorTermGate", "KillBackend",
    actual + "\nreturn {beginSystemContributorTermReview, confirmSystemContributorTerm, cancelSystemContributorTerm};");
const refreshOnly = {KillStore:{refreshSnapshot(){}}};
const ac = invoke(gate, refreshOnly);
const cpuOwner = invoke(gate, refreshOnly);
const selected = {pid:42, startTicks:123, comm:"fixture", killable:true};
assert.equal(ac.beginSystemContributorTermReview({...selected,startTicks:122}).receipt, null);
assert.equal(ac.beginSystemContributorTermReview({...selected,comm:"other"}).receipt, null);
assert.equal(ac.beginSystemContributorTermReview({...selected,startTicks:0}).receipt, null);
const receipt = ac.beginSystemContributorTermReview(selected).receipt;
assert.ok(receipt);
assert.equal(cpuOwner.beginSystemContributorTermReview(selected).receipt, null);
assert.equal(cpuOwner.cancelSystemContributorTerm({...receipt}), false);
assert.equal(cpuOwner.confirmSystemContributorTerm({...receipt}), false);
assert.equal(gate.calls, 0);
assert.equal(ac.cancelSystemContributorTerm(receipt), true);
assert.equal(ac.confirmSystemContributorTerm(receipt), false);
const next = cpuOwner.beginSystemContributorTermReview(selected).receipt;
assert.equal(cpuOwner.confirmSystemContributorTerm(next), true);
assert.equal(cpuOwner.confirmSystemContributorTerm(next), false);
assert.equal(gate.calls, 1);

// QML may emit pendingChanged before the derived contributorTermPending
// binding invalidates. The actual handler must still settle this receipt.
const resultSignal = view.split("function onPendingChanged()")[1].split("\n            }")[0];
let queued = [];
const shown = {id:1};
const statusBody = {
    contributorTermReceipt: shown, contributorTermPending: true, contributorTermFeedback: "REVIEW",
    contributorTermGate:{pending:null, feedback:"NOT READY"}
};
const pendingChanged = new Function("systemMonitorBody", "Qt", resultSignal);
const later = {callLater(fn){queued.push(fn)}};
pendingChanged(statusBody,later);
assert.equal(queued.length,1);
statusBody.contributorTermGate.feedback = "SIGNAL DISPATCH VERIFIED";
queued.shift()();
assert.equal(statusBody.contributorTermFeedback,"SIGNAL DISPATCH VERIFIED");
assert.equal(statusBody.contributorTermReceipt,null);
statusBody.contributorTermReceipt=shown;
pendingChanged(statusBody,later);
statusBody.contributorTermGate.pending = {id:2};
queued.shift()();
assert.match(statusBody.contributorTermFeedback,/RESULT UNAVAILABLE/);
assert.equal(statusBody.contributorTermGate.pending.id,2);

const soulSource = read("components/SystemHelpPolicy.js");
const soul = new Function(soulSource.replace(/^\.pragma library/m,"") + "\nreturn {slashInk,dataInk,page};")();
assert.equal(soul.slashInk("R/W & <live>: n%"), 'R<font color="#ffffff">/</font>W &amp; &lt;live&gt;: n%');
assert.equal(soul.slashInk("CPU // LOAD"), 'CPU <font color="#ffffff">//</font> LOAD');
assert.equal(soul.dataInk("CPU 12 // SLOT 2"), 'CPU 12 <font color="#ffffff">//</font> SLOT 2');
assert.equal(soul.dataInk("62.5% USED / 4 GiB"), '62<font color="#ffffff">.</font>5<font color="#ffffff">%</font> USED <font color="#ffffff">/</font> 4 <font color="#ffffff">GiB</font>');
assert.equal(soul.dataInk("R 4 MiB/s <sample> & W"), 'R 4 <font color="#ffffff">MiB/s</font> &lt;sample&gt; &amp; W');
assert.match(cpu,/useDataInk: monitorRowButton\.semanticSystemReadout && !monitorRowButton\.isPressed/);
const targetCaptionInk = cpu.match(/readonly property color captionInk:\s*([^\n]+\n[^\n]+)/)[1];
const pickCaptionInk = new Function("semanticSystemReadout","isPressed","isSelected","isHovered","dataAccent","foreground",
    "return " + targetCaptionInk);
assert.equal(pickCaptionInk(true,false,false,false,"cyan","cyan"),"cyan");
assert.equal(pickCaptionInk(true,false,false,false,"green","cyan"),"green");
assert.equal(pickCaptionInk(true,false,false,true,"green","orange"),"orange");
assert.equal(pickCaptionInk(true,false,true,true,"green","magenta"),"magenta");
assert.equal(pickCaptionInk(true,true,true,true,"green","black"),"black");
assert.match(cpu,/haloColor: monitorRowButton\.captionInk\s+plainValue: cpuPlusWindow\.monitorEntryTitle[\s\S]{0,140}color: monitorRowButton\.captionInk/);
assert.match(cpu,/haloColor: monitorRowButton\.dataAccent\s+plainValue: cpuPlusWindow\.monitorEntryMetric[\s\S]{0,140}color: useDataInk \? monitorRowButton\.dataAccent : monitorRowButton\.foreground/);
for (const category of ["CPU","MEMORY","GPU","STORAGE","NETWORK","SWAP","PSU"]) {
    const entry = soul.page(category);
    assert.equal(entry.length,4);
    assert.ok(entry.slice(1).every(value=>value.length>25),category+" needs role/readout/control explanation");
    assert.notEqual(entry[0],"SYSTEM");
}
assert.equal(soul.page("__proto__")[0],"SYSTEM");
assert.match(view,/SoulButton\s*\{\s*id: systemSoulButton/);
assert.match(view,/sourceComponent: SoulPopup\s*\{\s*id: systemSoulPopup/);
assert.ok(view.indexOf('id: systemSoulStrip') < view.indexOf('objectName: "systemMonitorMetricBox"'));
assert.match(read("components/SystemSlashText.qml"),/color === Colors.white \? Colors.cyan/);

// CPU++ opts in to floating Soul geometry and a standard managed close while
// the shared view's ordinary App Control host keeps the old inline strip.
const frame = read("components/WindowPanelFrame.qml");
const chrome = read("components/WidgetChrome.qml");
assert.match(cpu,/soulButtonMount: systemSoulCrevice\s+soulOverlayHost: sharedInstrumentPane/);
assert.match(view,/visible: systemMonitorBody.soulAvailable && !systemMonitorBody.floatingSoul/);
assert.match(view,/parent: systemMonitorBody.floatingSoul\s*\? systemMonitorBody.soulOverlayHost : systemSoulStrip/);
assert.match(view,/parent.height - y - inset/);
assert.match(cpu,/managedCloseBlackBacking: true/);
assert.match(frame,/property bool managedCloseBlackBacking: true/);
assert.match(frame,/closeBlackBacking: panelFrame.managedCloseBlackBacking/);
assert.match(chrome,/washSafePerimeter: root.washSafePerimeter \|\| root.closeBlackBacking/);
assert.match(chrome,/useStandardActionFace: root.closeBlackBacking/);

const fixture = read("tests/cpuplus/fixtures/SystemMonitorPinnedNative.qml");
const soulY = /y: Math.max\(selectedMonitorIdentity\.y, Math.min\(systemMonitorBody\.y - height,[^}]+?selectedMonitorIdentityRole\.height - height\) \/ 2\)\)/;
assert.match(cpu,soulY);
assert.match(fixture,soulY);
assert.equal(cpu.match(soulY)[0].replace(/\s/g,""),fixture.match(soulY)[0].replace(/\s/g,""));
assert.match(cpu,/id: selectedMonitorIdentityRole[\s\S]*?anchors.rightMargin: systemSoulCrevice.visible \? systemSoulCrevice.width \+ 4 : 0/);

{
    const chrome = cpu.slice(cpu.indexOf("id: cpuChrome"), cpu.indexOf("id: cpuHeaderExtras"));
    const rail = cpu.slice(cpu.indexOf("id: modeRail"), cpu.indexOf("id: sampledGlowTestControls"));
    const modes = cpu.slice(cpu.indexOf("id: modeButtonRow"), cpu.indexOf("model: cpuPlusWindow.modes",cpu.indexOf("id: modeButtonRow")));
    const widget = read("components/WidgetChrome.qml");
    const frame = read("components/WindowPanelFrame.qml");
    assert.match(chrome,/managedHeaderTop: 12 - y/);
    assert.match(frame,/headerTop: panelFrame\.managedHeaderTop/);
    assert.match(widget,/id: header[\s\S]*?y: root\.headerTop/);
    assert.match(widget,/y: header\.y \+ header\.height \+ root\.dividerTopGap/);
    assert.match(modes,/anchors\.top: parent\.top/);
    const frameY = Number(chrome.match(/\by: (-?\d+)/)[1]);
    const headerTop = frameY + (12 - frameY);
    assert.equal(headerTop,12);
    const headerHeight = Number(widget.match(/height: root\.enlargedPlasticKeys \? 42 : (\d+)/)[1]);
    const dividerTopGap = Number(frame.match(/property int managedDividerTopGap: (\d+)/)[1]);
    const dividerHeight = Number(widget.match(/id: divider[\s\S]*?height: (\d+)/)[1]);
    const bodyGap=Number(frame.match(/property int managedBodyGap: (\d+)/)[1]);
    assert.equal(bodyGap,10);
    assert.match(widget,/y: divider\.y \+ divider\.height \+ root\.bodyGap/);
    assert.match(rail,/height: modeButtonRow.y \+ modeButtonRow.height \+ 8/);
    assert.match(modes,/anchors\.topMargin: cpuChrome.y \+ cpuChrome.managedBodyTop/);
    assert.match(modes,/anchors\.leftMargin: 8/);
    assert.match(modes,/anchors\.rightMargin: 8/);
}

{
    const appControl = read("widgets/AppControlW.qml");
    const telemetry = read("services/system/SystemTelemetry.qml");
    const method = appControl.match(/    function systemIconFor\(entry\) \{[\s\S]*?\n    \}/)[0];
    const icon = require("node:vm").runInNewContext("(" + method.trim() + ")");
    // These are the glyphs the shared role icon and CPU++ selector render.
    assert.match(view, /controller\.systemIconFor\(/);
    assert.match(cpu, /return appControlWindow\.monitorResultIcon\(entry\)/);
    assert.match(appControl, /if \(entry\._systemRecord\)\s*return systemIconFor\(entry\)/);
    assert.ok(telemetry.includes('DEVTYPE=drm_connector'));
    for (const name of ["Radeon Ellesmere", "Quadro K4200", "CARD42-Future Silicon"]) {
        assert.equal(icon({category:"GPU", drmKind:"card", displayRelated:true, name}), "󰢮");
    }
    assert.equal(icon({category:"GPU", drmKind:"connector", name:"External screen"}), "󰍹");
    assert.equal(icon({category:"GPU", drmKind:"connector", name:"CARD1-DP-1", displayRelated:false}), "󰍹");
    assert.equal(icon({category:"CPU"}), "");
}

assert.match(cpu,/readonly property string separatorInk:\s*semanticSystemReadout && !isPressed && \(isHovered \|\| isSelected\)\s*\? String\(captionInk\) : ""/);
assert.match(cpu,/id: monitorRowGlyph[\s\S]{0,2100}color:\s*monitorRowButton.semanticSystemReadout\s*\? monitorRowButton.captionInk/);
assert.equal((cpu.match(/dataSeparatorInk: monitorRowButton.separatorInk/g) || []).length,1);
assert.match(cpu,/dataSeparatorInk: monitorRowButton.separatorInk[\s\S]{0,320}plainValue: cpuPlusWindow.monitorEntryTitle/);
assert.match(cpu,/dataSeparatorInk: ""[\s\S]{0,320}plainValue: cpuPlusWindow.monitorEntryMetric/);
assert.equal(soul.dataInk("1.2 GiB/s // 8% • USED", "#e67333"), '1<font color="#ffffff">.</font>2 <font color="#ffffff">GiB/s</font> <font color="#e67333">//</font> 8<font color="#ffffff">%</font> <font color="#e67333">•</font> USED');
assert.equal(soul.dataInk("RAM • USED", '"><bad>'), "RAM • USED");
