const {test}=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const P=new Function(read("services/forest/ForestCapacityPolicy.js")+";return {passiveReport,passiveReadout};")();
const C=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,coverage};")();
const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {channelIds};")();
test("P2C report carries only bounded host hints from existing completed check",()=>{
    const original={hostRam:"12288",cpuVisible:"16",cpuAffinity:"8",model:{name:"PRIVATE"},gpuCards:[{card:"SECRET"}],ollamaVersion:"PRIVATE",authority:true};
    const report=P.passiveReport("OBSERVED",original);
    assert.deepEqual(report,{status:"OBSERVED",hostRam:"12288",cpuVisible:"16",cpuAffinity:"8"});
    assert.match(P.passiveReadout(report).join(" "),/NOT RESOURCE ADMISSION/);
    for(const status of ["NOT_CHECKED","CHECKING","STALE","UNAVAILABLE"]){
        const retired=P.passiveReport(status,original);
        assert.deepEqual(retired,{status,hostRam:"?",cpuVisible:"?",cpuAffinity:"?"});
        assert.doesNotMatch(P.passiveReadout(retired).join(" "),/12288|PRIVATE|SECRET/);
    }
    assert.equal(P.passiveReport("READY",original),null);
    assert.deepEqual(P.passiveReport("OBSERVED",{hostRam:"-1",cpuVisible:"9007199254740992",cpuAffinity:"x"}),{status:"OBSERVED",hostRam:"?",cpuVisible:"?",cpuAffinity:"?"});
    assert.match(P.passiveReadout(null)[0],/NO OWNER REPORT/);
});
test("existing owner feeds both consumers; no new history, resource interface or acquisition",()=>{
    const row=C.entries().find(r=>r.id==="forest-capacity-diagnostic");
    assert.ok(row);assert.deepEqual(C.coverage(row.id),{activity:false,resources:false,comparison:false});
    assert.equal(H.channelIds("ALL").length,163);
    const adapter=read("widgets/ForestHardwareCapacityView.qml");
    assert.equal((adapter.match(/ForestCapacityAdapter \{/g)||[]).length,1);
    assert.match(adapter,/CapacityPolicy.passiveReport\(capacity.status, capacity.data\)/);
    assert.match(read("widgets/ForestDiagnosticsMenu.qml"),/passiveCapacityReport: capacityView.passiveCapacityReport/);
    assert.match(read("widgets/ForestW.qml"),/passiveCapacityReport: fixtureOnly \? null : forestDiagnosticsPopup.passiveCapacityReport/);
    assert.equal((read("shell.qml").match(/forestCapacityReport: forestWindow.passiveCapacityReport/g)||[]).length,2);
    assert.match(read("widgets/CpuPlusW.qml"),/forestCapacityReport: cpuPlusWindow.forestCapacityReport/);
    const pane=read("widgets/cpuplus/CpuPlusResourceDiagnosticsPane.qml");
    assert.match(pane,/CapacityPolicy.passiveReadout\(root.forestCapacityReport\)/);
    assert.match(read("widgets/TomographW.qml"),/CapacityPolicy.passiveReadout\(report\)/);
});
