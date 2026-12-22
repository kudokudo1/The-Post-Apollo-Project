import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";
const get = path => readFileSync(new URL("../../" + path, import.meta.url), "utf8");
const cpu = get("widgets/CpuPlusW.qml");
const shell = get("shell.qml");
const view = get("widgets/appcontrol/SystemMonitorView.qml");
const owner = get("services/system/SystemTelemetry.qml");
const f = cpu.match(/function toggleSystemDetail\(\) \{[\s\S]*?^    \}/m)[0];
let refreshes = 0;
const ctx = vm.createContext({
    systemTelemetry:{acquisitionAccounting:{attempts:7}},
    systemDetailSubscribed:true, systemDetailMinimumAttempt:0,
    refreshSharedMonitors(){ refreshes++; }
});
vm.runInContext(f + "\n toggleSystemDetail()", ctx);
assert.equal(ctx.systemDetailSubscribed, false);
assert.equal(refreshes, 0);
vm.runInContext("toggleSystemDetail()", ctx);
assert.equal(ctx.systemDetailSubscribed, true);
assert.equal(ctx.systemDetailMinimumAttempt, 8);
assert.equal(refreshes, 1);
assert.match(shell, /cpuDetail, subscribed: cpuPlusWindow\.systemDetailSubscribed/);
assert.match(shell, /appDetail, subscribed: true/);
assert.match(view, /detailAvailable[\s\S]{0,60}\? controller.contributorRows/);
assert.match(view, /onDetailAvailableChanged:[\s\S]{0,100}closeContributorReview/);
assert.match(owner, /publishObservationRows\(payload\);[\s\S]{0,160}detailPublishedAttempt = systemTelemetry.acquisitionAccounting.attempts/);
console.log("PASS CPU++ actual toggle handler, stale in-flight attempt fence, shared model and owner wiring");
