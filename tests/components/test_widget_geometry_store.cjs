const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("services/tesseract/WidgetGeometryPolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
const plain=x=>JSON.parse(JSON.stringify(x));
const snapshot={level:"expanded",position:{output:"DP-5",x:300,y:120},positionLocked:true,dimensionLocked:false};
test("versioned roundtrip preserves requested geometry and locks",()=>{
    const d=policy.put(policy.initialDocument(),"prism",snapshot);
    assert.ok(d.ok);
    assert.deepEqual(plain(policy.parse(JSON.stringify(d.document))),plain(d));
    assert.deepEqual(plain(policy.forOutput(d.document,"prism","DP-5")),{...snapshot,positionDeferred:false});
});
test("missing or different output defers position without moving another monitor",()=>{
    const d=policy.put(policy.initialDocument(),"prism",snapshot).document;
    for(const output of ["DP-1",null,""]){
        assert.deepEqual(plain(policy.forOutput(d,"prism",output)),
            {level:"expanded",position:null,positionLocked:false,dimensionLocked:false,positionDeferred:true});
        assert.deepEqual(plain(d.records.prism),snapshot);
    }
});
test("reject invalid, unknown and future records without rewriting",()=>{
    assert.equal(policy.parse("{").reason,"INVALID_JSON");
    assert.equal(policy.parse(" ".repeat(16385)).reason,"INVALID_SIZE");
    assert.equal(policy.parse('{"version":2,"records":{}}').reason,"UNSUPPORTED_VERSION");
    assert.equal(policy.put(policy.initialDocument(),"other",snapshot).reason,"UNKNOWN_WIDGET");
    for(const next of [
        {...snapshot,level:"huge"},{...snapshot,position:null},
        {...snapshot,positionLocked:"true"},{...snapshot,position:{output:"DP-5",x:0.1,y:10}},
        {...snapshot,position:{output:"DP-5",x:1000001,y:10}},
        {...snapshot,position:{output:"bad/output",x:0,y:0}},
        {...snapshot,command:"evil"},{...snapshot,open:true}
    ]) assert.equal(policy.put(policy.initialDocument(),"prism",next).reason,"INVALID_RECORD");
    assert.equal(policy.parse('{"version":1,"records":{"__proto__":{}}}').reason,"UNKNOWN_WIDGET");
});
test("default dock placement and independent dimension lock are valid",()=>{
    const v={level:"compact",position:null,positionLocked:false,dimensionLocked:true};
    const result=policy.put(policy.initialDocument(),"prism",v);
    assert.ok(result.ok);
    assert.deepEqual(plain(result.document.records.prism),v);
});
test("put is immutable and later accepted snapshot wins",()=>{
    const original=policy.initialDocument();
    const first=policy.put(original,"prism",snapshot).document;
    const next=policy.put(first,"prism",{...snapshot,level:"large"}).document;
    assert.deepEqual(plain(original),{version:1,records:{}});
    assert.equal(first.records.prism.level,"expanded");
    assert.equal(next.records.prism.level,"large");
});
test("store uses one explicit atomic writer, no startup write or auto-open",()=>{
    const s=read("services/tesseract/WidgetGeometryStore.qml");
    assert.match(s,/Quickshell\.dataDir \+ "\/widget-geometry-v1\.json"/);
    assert.equal((s.match(/\bFileView\s*\{/g)||[]).length,1);
    assert.match(s,/atomicWrites: true/);
    assert.match(s,/watchChanges: false/);
    assert.match(s,/Policy.put\(queuedDocument \|\| pendingDocument \|\| document/);
    assert.match(s,/if \(store.queuedDocument\) store.flush\(\);\s*else store.geometrySaved\(\)/);
    assert.match(s,/onSaved: \{/);
    assert.match(s,/onSaveFailed: function\(error\)/);
    assert.match(s,/storageState !== "ready" && storageState !== "empty" && storageState !== "saving"/);
    assert.doesNotMatch(s,/Component.onCompleted|Process\s*\{|menuOpen|setGeometryLocks/);
});
