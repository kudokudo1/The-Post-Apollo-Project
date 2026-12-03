"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const source=fs.readFileSync(path.resolve(__dirname,"../../services/kill/KillDetailSession.qml"),"utf8");
test("selection updates history immediately but never launches a detail request",()=>{
    const a=source.indexOf("    function rebind()");
    const b=source.indexOf("    function accept(",a);
    assert.ok(a>=0&&b>a);
    const run=new Function(`let ready=true,resourceEvidence=null,currentEntry=null,state={taskHistoryPid:0},calls=[],graph={
        clearDetailHistory(){calls.push("clear")},
        miniCpuHistory(){return []},
        resetForSelection(row){state.taskHistoryPid=row.pid;calls.push("reset:"+row.pid)},
        refreshDetailProbe(row){calls.push("sample:"+row.pid)}
    };`+source.slice(a,b)+`
    return {select(row){currentEntry=row;rebind()},tick:refresh,calls};`)();
    for(let pid=2;pid<100;pid++)run.select({pid});
    assert.equal(run.calls.filter(x=>x.startsWith("sample:")).length,0);
    assert.equal(run.calls.at(-1),"reset:99");
    run.tick();
    assert.equal(run.calls.at(-1),"sample:99");
    run.select(null);
    run.tick();
    assert.equal(run.calls.filter(x=>x.startsWith("sample:")).length,1);
});
test("one existing cadence is bound to consumer demand rather than identity",()=>{
    assert.equal((source.match(/\bTimer\s*\{/g)||[]).length,1);
    assert.match(source,/interval: 1000/);
    assert.match(source,/running: root.ready && root.collectionAllowed && \(root.cpuActive \|\| root.donorActive\)/);
    assert.doesNotMatch(source,/triggeredOnStart:\s*true|\.restart\(/);
    assert.match(source,/onTriggered: root.refresh\(\)/);
});
