"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const qml=fs.readFileSync(path.resolve(__dirname,"../../widgets/appcontrol/SystemMonitorView.qml"),"utf8");
const a=qml.indexOf("                ListView {\n                    id: contributorScroll");
const z=qml.indexOf("                NeonScrollBar {",a);
const list=qml.slice(a,z);
test("one contributor model uses a native finite viewport in the pinned host",()=>{
    assert.ok(a>=0&&z>a);
    assert.match(list,/model: controller\.contributorRows\(systemMonitorBody.currentComponent\)/);
    assert.doesNotMatch(list,/\bRepeater\s*\{/);
    assert.match(list,/cacheBuffer: 80/);
    assert.match(list,/reuseItems: false/);
    assert.match(list,/clip: systemMonitorBody.pinnedInstrument/);
    assert.match(list,/interactive: systemMonitorBody.pinnedInstrument && contentHeight > height/);
        assert.match(qml,/readonly property real pinnedDetailsHeight:\s*Math.max\(0, height - fixedInstrument.height - spacing/);
    assert.match(qml,/height: systemMonitorBody.pinnedInstrument \? systemMonitorBody.pinnedDetailsHeight\s*: contributorScroll.fullFlowHeight/);
    assert.match(qml,/flickable: contributorScroll/);
    assert.match(qml,/contributorScroll.positionViewAtBeginning\(\)/);
});
test("row geometry, source order, note and action remain intact",()=>{
    assert.match(list,/width: Math.max\(0, parent.width - 8\)\s*height: 38/);
    assert.match(list,/count \* 38 \+ Math.max\(0, count - 1\) \* systemMonitorBody.spacing/);
    assert.match(list,/required property var modelData/);
    assert.match(list,/String\(contributorRow.modelData.name \|\| "PROCESS"\)/);
    assert.match(list,/String\(contributorRow.modelData.valueText \|\| ""\)/);
    assert.match(list,/!!contributorRow.modelData.killable\s*&& Number\.isSafeInteger\(contributorRow.modelData.pid\)\s*&& contributorRow.modelData.pid > 1/);
    assert.match(list,/systemMonitorBody.beginContributorReview\(\s*contributorRow.modelData\s*\)/);
    assert.match(list,/text: contributorRow.modelData.startTicks > 0 \? "TERM" : "NO ID"/);
    assert.match(list,/text: "⚙"/);
    assert.match(list,/NO PER-PROCESS ATTRIBUTION AVAILABLE/);
    assert.match(list,/visible: contributorScroll.count === 0/);
    assert.doesNotMatch(list,/\.slice\(|\.sort\(|\.filter\(/);
});

const vm=require("node:vm");
const labelSource=fs.readFileSync(path.resolve(__dirname,"../../components/MemoryProcessLabel.js"),"utf8");
const paletteSource=fs.readFileSync(path.resolve(__dirname,"../../components/SystemHelpPolicy.js"),"utf8");
const label={}; const palette={};
vm.runInNewContext(labelSource.replace(/^\.pragma library/m,""),label);
vm.runInNewContext(paletteSource.replace(/^\.pragma library/m,""),palette);
test("bounded known roles come from leading child switches and an agreeing Chromium owner",()=>{
    const base={name:"brave",comm:"brave",pid:18};
    for(const [args,role] of [
        ["/opt/brave/brave --type=renderer --private-hint=secret","RENDERER"],
        ["brave --type=gpu-process","GPU"],
        ["brave --type=utility --utility-sub-type=network.mojom.NetworkService","NETWORK"],
        ["brave --type=utility --utility-sub-type=audio.mojom.AudioService","AUDIO"],
        ["brave --type=utility --utility-sub-type=other.mojom.PrivateName","UTILITY"],
        ["brave --type=zygote --no-zygote-sandbox","ZYGOTE"]
    ]) {
        const output=label.presentation({...base,args},true);
        assert.equal(output.label,"Brave // "+role);
        assert.equal(output.secondary,"PID 18");
        assert.doesNotMatch(JSON.stringify(output),/secret|PrivateName|--type/);
    }
    const repeated={...base,args:"brave --type=renderer"};
    assert.equal(label.presentation(repeated,true).label,label.presentation({...repeated,pid:19},true).label);
    assert.notEqual(label.presentation(repeated,true).secondary,label.presentation({...repeated,pid:19},true).secondary);
});
test("unknown, malformed, truncated, or census-only metadata safely falls back",()=>{
    const base={name:"brave",comm:"brave",pid:18};
    for(const args of [
        "brave --type=renderer-extra",
        "brave --type=renderer --type=gpu-process",
        "brave --type=renderer.service",
        "brave https://example.test/--type=renderer",
        'brave --profile-name="foo --type=renderer"',
        'brave --type="renderer"',
        "unrelated --type=renderer",
        "brave --type=renderer\n",
        "brave --type=renderer --utility-sub-type=audio.mojom.AudioService",
        "a".repeat(746)+"brave --type=renderer-extra"
    ]) assert.equal(label.presentation({...base,args},true).label,"Brave // PID 18");
    assert.equal(label.presentation({name:"Chat",pid:30,args:"brave --type=renderer"},true).label,"Chat // PID 30");
    assert.equal(label.presentation({name:"autotiling",pid:31},true).label,"autotiling // PID 31");
    assert.equal(label.presentation({...base,args:"brave --type=renderer"},false).label,"Brave // PID 18");
    assert.equal(label.presentation({...base,censusLean:true,args:"brave --type=renderer"},true).label,"Brave // PID 18");
    assert.equal(label.presentation({name:"/private/path/task",pid:"3"},true).label,"task // PID ?");
    assert.equal(palette.slashInk(label.presentation({name:"<b>&",pid:7},false).label),
        '&lt;b&gt;&amp; <font color="#ffffff">//</font> PID 7');
});
