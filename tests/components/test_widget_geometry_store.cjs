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

test("shell mounts a single store and Prism owns startup recovery and explicit save",()=>{
    const shell=read("shell.qml"), prism=read("widgets/PrismW.qml"), menu=read("components/TesseractMenu.qml");
    assert.equal((shell.match(/TesseractBackend\.WidgetGeometryStore\s*\{/g)||[]).length,1);
    assert.match(shell,/geometryStore: widgetGeometryStore/);
    assert.match(prism,/Component.onCompleted: Qt.callLater\(root.recoverGeometry\)/);
    assert.match(prism,/function onStorageStateChanged\(\) \{ Qt.callLater\(root.recoverGeometry\)/);
    assert.match(prism,/if \(geometryRecovered \|\| !geometryStore\) return false/);
    assert.match(prism,/if \(geometryStorageState === "ready" && !root.screen\) return false/);
    assert.match(prism,/if \(geometryStorageState === "ready" && savedGeometry\)/);
    assert.match(prism,/replaceOtherOutput !== geometryDeferred/);
    assert.match(prism,/if \(!descendantOpen\) root.saveGeometry\(replaceOtherOutput\)/);
    assert.match(menu,/property bool persistenceSupported: false/);
    assert.match(menu,/label: root.persistenceDeferred \? "REPLACE SAVED OUTPUT" : "SAVE GEOMETRY"/);
    assert.doesNotMatch(menu,/child\.persistenceSupported/);
    assert.match(prism,/geometryMatchesSaved \? "SAVED" : "SESSION ONLY/);
});
test("actual recovery/save owner functions never reopen, write at startup or overwrite another output implicitly",()=>{
    const q=read("widgets/PrismW.qml");
    const src=q.slice(q.indexOf("    function samePosition("),q.indexOf("    onGeometryStoreChanged:"));
    let writes=[];
    const state={geometryRecovered:false,geometryStore:{save:(id,s)=>{writes.push({id,s});return true}},
        geometryStorageState:"loading",savedGeometry:{...snapshot,positionDeferred:false},
        root:{screen:{name:"DP-5"}},chassisLevel:"compact",requestedPosition:null,
        positionLocked:false,dimensionLocked:false,menuOpen:false,tesseractOpen:false,
        geometrySaveAvailable:true,geometryDeferred:false};
    const api=Function("state","with(state){"+src+";return {recoverGeometry,saveGeometry,samePosition};}")(state);
    assert.equal(api.recoverGeometry(),false);
    state.geometryStorageState="ready";
    state.root.screen=null;
    assert.equal(api.recoverGeometry(),false);
    state.root.screen={name:"DP-5"};
    assert.equal(api.recoverGeometry(),true);
    assert.equal(state.chassisLevel,"expanded");
    assert.deepEqual(state.requestedPosition,snapshot.position);
    assert.equal(state.positionLocked,true);
    assert.equal(state.menuOpen,false);
    assert.equal(writes.length,0);
    assert.equal(api.recoverGeometry(),false);
    assert.equal(api.saveGeometry(false),false);
    state.menuOpen=true;state.tesseractOpen=true;
    state.geometryDeferred=true;
    assert.equal(api.saveGeometry(false),false);
    assert.equal(api.saveGeometry(true),true);
    assert.equal(writes.length,1);
    assert.deepEqual(writes[0],{id:"prism",s:snapshot});
    state.geometryDeferred=false;
    state.geometrySaveAvailable=false;
    assert.equal(api.saveGeometry(false),false);
    assert.equal(api.samePosition({x:1,y:2,output:"DP-5"},{output:"DP-5",y:2,x:1}),true);
    assert.equal(api.samePosition({x:1,y:2,output:"DP-5"},null),false);
});
