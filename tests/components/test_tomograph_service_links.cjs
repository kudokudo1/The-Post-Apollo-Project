const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const C=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,evidenceLinks};")();
const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {filters};")();
test("only audited services expose evidence shortcuts",()=>{
    const rows=C.entries();
    assert.equal(rows.filter(r=>C.evidenceLinks(r.id).activity).length,5);
    assert.equal(rows.filter(r=>C.evidenceLinks(r.id).resource).length,1);
    for(const row of rows){
        const e=C.evidenceLinks(row.id);
        if(e.activity)assert.ok(H.filters().includes(e.activity));
    }
    assert.deepEqual(C.evidenceLinks("kill-store"),{activity:"KILL",resource:"mini-history-bank"});
    assert.deepEqual(C.evidenceLinks("unknown"),{activity:"",resource:""});
    assert.deepEqual(C.evidenceLinks("constructor"),{activity:"",resource:""});
});
test("shortcuts navigate only, resource read remains manual",()=>{
    const w=read("widgets/TomographW.qml");
    assert.match(w,/root.openServiceActivity\(modelData.id\)/);
    assert.match(w,/root.openServiceResources\(modelData.id\)/);
    assert.match(w,/selectHistoryFilter\(link\)/);
    assert.match(w,/RESOURCE ACCOUNTING \/\/ /);
    assert.doesNotMatch(w,/resourceReader\(\)/);
});
