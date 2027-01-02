const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("services/tesseract/WidgetGeometryPolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
const plain=x=>JSON.parse(JSON.stringify(x));
const snapshot={level:"expanded",position:{output:"DP-5",x:300,y:120},positionLocked:true,dimensionLocked:false,keepOpen:false,startupReopen:false};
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
            {level:"expanded",position:null,positionLocked:false,dimensionLocked:false,keepOpen:false,startupReopen:false,positionDeferred:true});
        assert.deepEqual(plain(d.records.prism),snapshot);
    }
});
test("reject invalid, unknown and future records without rewriting",()=>{
    assert.equal(policy.parse("{").reason,"INVALID_JSON");
    assert.equal(policy.parse(" ".repeat(16385)).reason,"INVALID_SIZE");
    assert.equal(policy.parse('{"version":3,"records":{}}').reason,"UNSUPPORTED_VERSION");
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
    const v={level:"compact",position:null,positionLocked:false,dimensionLocked:true,keepOpen:false,startupReopen:false};
    const result=policy.put(policy.initialDocument(),"prism",v);
    assert.ok(result.ok);
    assert.deepEqual(plain(result.document.records.prism),v);
});
test("put is immutable and later accepted snapshot wins",()=>{
    const original=policy.initialDocument();
    const first=policy.put(original,"prism",snapshot).document;
    const next=policy.put(first,"prism",{...snapshot,level:"large"}).document;
    assert.deepEqual(plain(original),{version:2,records:{}});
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
    const save = menu.slice(menu.indexOf("SaveButton {"), menu.indexOf("SoulPopupText {", menu.indexOf("SaveButton {")));
    assert.match(save,/id: geometrySave/);
    assert.match(save,/actionCaption: root.persistenceDeferred \? "Replace saved output geometry" : "Save geometry"/);
    assert.match(save,/available: root.persistenceSupported && root.persistenceAvailable && root.ownerControlsActive/);
    assert.match(save,/onSaveRequested: root.geometrySaveRequested\(root.persistenceDeferred\)/);
    assert.match(menu,/kind: "save-geometry", label: geometrySave.actionCaption, key: geometrySave/);
    assert.match(menu,/root.persistenceDeferred \? "REPLACE SAVED OUTPUT \/\/ " : ""/);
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
        positionLocked:false,dimensionLocked:false,keepOpen:false,startupReopen:false,startupVisibilityTouched:false,menuOpen:false,tesseractOpen:false,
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

test("V1 records migrate without enabling lifecycle; future or mixed schemas refuse",()=>{
    const {keepOpen,startupReopen,...old}=snapshot;
    const original={version:1,records:{prism:old}};
    const loaded=policy.parse(JSON.stringify(original));
    assert.ok(loaded.ok);
    assert.equal(loaded.document.version,2);
    assert.deepEqual(plain(loaded.document.records.prism),snapshot);
    assert.equal(policy.parse(JSON.stringify({version:1,records:{prism:snapshot}})).reason,"INVALID_RECORD");
    assert.equal(policy.put(policy.initialDocument(),"prism",{...snapshot,keepOpen:"true"}).reason,"INVALID_RECORD");
    assert.equal(policy.put(policy.initialDocument(),"prism",{...snapshot,startupReopen:1}).reason,"INVALID_RECORD");
    const opted=policy.put(loaded.document,"prism",{...snapshot,keepOpen:true,startupReopen:true}).document;
    assert.equal(policy.forOutput(opted,"prism","DP-5").startupReopen,true);
    assert.equal(policy.forOutput(opted,"prism","DP-1").positionDeferred,true);
});
test("startup respawn is one-shot, output-scoped and yields to prior operator visibility",()=>{
    const q=read("widgets/PrismW.qml");
    const src=q.slice(q.indexOf("    function samePosition("),q.indexOf("    onGeometryStoreChanged:"));
    for(const deferred of [false,true]) for(const touched of [false,true]){
        const state={geometryRecovered:false,geometryStore:{},geometryStorageState:"ready",
            savedGeometry:{...snapshot,keepOpen:true,startupReopen:true,positionDeferred:deferred},
            root:{screen:{name:"DP-5"}},chassisLevel:"compact",requestedPosition:null,
            positionLocked:false,dimensionLocked:false,keepOpen:false,startupReopen:false,
            startupVisibilityTouched:touched,menuOpen:false};
        const api=Function("state","with(state){"+src+";return {recoverGeometry};}")(state);
        assert.equal(api.recoverGeometry(),true);
        assert.equal(state.menuOpen,!deferred&&!touched);
        assert.equal(state.keepOpen,true);
        state.menuOpen=false;
        assert.equal(api.recoverGeometry(),false);
        assert.equal(state.menuOpen,false);
    }
});
test("actual keep-open gates preserve explicit Close and nested controls",()=>{
    const q=read("widgets/PrismW.qml"),menu=read("components/TesseractMenu.qml");
    const src=q.slice(q.indexOf("    function setLifecyclePreferences("),q.indexOf("    function requestChassisLevel("));
    const state={menuOpen:true,tesseractOpen:true,geometryReady:true,keepOpen:false,startupReopen:false,startupVisibilityTouched:false};
    const api=Function("state","with(state){"+src+";return {setLifecyclePreferences,toggle,requestClose};}")(state);
    assert.equal(api.setLifecyclePreferences(true,true),true);
    assert.equal(api.toggle(),false);
    assert.equal(api.requestClose(false),false);
    assert.equal(state.menuOpen,true);
    assert.equal(api.requestClose(true),true);
    assert.equal(state.menuOpen,false);
    assert.equal(api.toggle(),true);
    assert.equal(state.menuOpen,true);
    assert.equal(state.startupVisibilityTouched,true);
    assert.equal(api.setLifecyclePreferences(false,false),true);
    assert.equal(api.toggle(),true);
    assert.equal(state.menuOpen,false);
    assert.match(q,/onCloseRequested: root.requestClose\(true\)/);
    assert.match(q,/else if \(!prismHelpContent\.closeDescendant\(\)\) root\.requestClose\(false\)/);
    assert.match(q,/if \(!descendantOpen\) root.setLifecyclePreferences\(keep, reopen\)/);
    assert.match(menu,/property bool lifecycleSupported: false/);
    assert.doesNotMatch(menu,/child\.lifecycleSupported/);
});

test("DW5d enrolled pilot records coexist with legacy Prism and defer mismatched outputs",()=>{
    const first=policy.put(policy.initialDocument(),"prism",snapshot).document;
    const t=policy.put(first,"tomograph",{...snapshot,level:"large",startupReopen:true});
    assert.ok(t.ok);
    const c=policy.put(t.document,"cherry",{...snapshot,keepOpen:true});
    assert.ok(c.ok);
    assert.deepEqual(plain(c.document.records.prism),snapshot);
    assert.equal(policy.forOutput(c.document,"tomograph","DP-1").positionDeferred,true);
    assert.equal(policy.forOutput(c.document,"tomograph","DP-5").level,"large");
    assert.equal(policy.forOutput(c.document,"cherry","DP-5").keepOpen,true);
    assert.deepEqual(plain(policy.parse(JSON.stringify(c.document))),plain(c));
});
test("DW5d actual pilot recovery and save functions preserve explicit consent and one shared writer",()=>{
    const sh=read("shell.qml");
    assert.equal((sh.match(/TesseractBackend\.WidgetGeometryStore\s*\{/g)||[]).length,1);
    for(const [path,id] of [["widgets/TomographW.qml","tomograph"],["modules/HyperVoice.qml","cherry"]]){
        const q=read(path), src=q.slice(q.indexOf("    function samePosition("),q.indexOf("    onGeometryStoreChanged:"));
        for(const deferred of [false,true]) for(const touched of [false,true]){
            const writes=[];
            const state={geometryRecovered:false,geometryStore:{save:(id,s)=>{writes.push({id,s});return true}},
                geometryStorageState:"ready",screen:{name:"DP-5"},savedGeometry:{...snapshot,level:"large",startupReopen:true,positionDeferred:deferred},
                chassisLevel:"compact",requestedPosition:null,positionLocked:false,dimensionLocked:false,keepOpen:false,startupReopen:false,
                startupVisibilityTouched:touched,menuOpen:false,geometryDeferred:deferred,geometryReady:true,geometrySaveAvailable:true,storedLevel:"large"};
            const api=Function("state","with(state){"+src+";return {recoverGeometry,saveGeometry,toggle,requestClose};}")(state);
            assert.equal(api.recoverGeometry(),true);
            assert.equal(state.chassisLevel,"fullscreen");
            assert.equal(state.menuOpen,!deferred&&!touched);
            assert.equal(writes.length,0);
            assert.equal(api.recoverGeometry(),false);
            state.menuOpen=true;
            assert.equal(api.saveGeometry(!deferred),false);
            assert.equal(api.saveGeometry(deferred),true);
            assert.equal(writes[0].id,id);
            assert.equal(writes[0].s.level,"large");
            state.keepOpen=true;
            assert.equal(api.toggle(),false);
            assert.equal(api.requestClose(false),false);
            assert.equal(api.requestClose(true),true);
        }
    }
});

test("Creation Station geometry is a distinct record without replacing Projector",()=>{
    const prism=policy.put(policy.initialDocument(),"prism",snapshot).document;
    const workshop={...snapshot,position:{output:"DP-5",x:620,y:500},level:"large",dimensionLocked:true};
    const next=policy.put(prism,"creation-station",workshop);
    assert.ok(next.ok);
    assert.deepEqual(plain(next.document.records.prism),snapshot);
    assert.deepEqual(plain(next.document.records["creation-station"]),workshop);
    assert.deepEqual(plain(policy.forOutput(next.document,"creation-station","DP-5")),{...workshop,positionDeferred:false});
    assert.equal(policy.forOutput(next.document,"creation-station","DP-1").positionDeferred,true);
    assert.equal(policy.put(prism,"music-creation-station",workshop).reason,"INVALID_RECORD");
    const music=policy.put(next.document,"music-creation-station",{...workshop,level:"fixed"});
    assert.ok(music.ok);assert.deepEqual(plain(music.document.records["creation-station"]),workshop);
    assert.equal(music.document.records["music-creation-station"].level,"fixed");
});

test("Soul record is independent, saved own requested position, defers other output",()=>{
    const prism=policy.put(policy.initialDocument(),"prism",snapshot).document;
    const soul={...snapshot,position:{output:"DP-5",x:453,y:165},positionLocked:false};
    const doc=policy.put(prism,"soul",soul).document;
    assert.deepEqual(plain(doc.records.prism),snapshot);
    assert.deepEqual(plain(policy.forOutput(doc,"soul","DP-5")),{...soul,positionDeferred:false});
    assert.equal(policy.forOutput(doc,"soul","DP-6").positionDeferred,true);
});

test("Git and Company enroll independent geometry in the original single store",()=>{
    const first=policy.put(policy.initialDocument(),"git",snapshot);
    const second=policy.put(first.document,"company",{...snapshot,position:{output:"DP-5",x:50,y:90}});
    assert.ok(first.ok&&second.ok);
    assert.deepEqual(plain(second.document.records.git),snapshot);
    assert.equal(second.document.records.company.position.x,50);
    assert.equal(policy.forOutput(second.document,"git","DP-1").positionDeferred,true);
    assert.equal(policy.forOutput(second.document,"company","DP-5").position.x,50);
    for(const [file,id] of [["GitW","git"],["CompanyNetworkW","company"]]){
        const q=read("widgets/"+file+".qml");
        assert.match(q,/ManagedTopLeftPlacement/);assert.ok(q.includes('widgetId:"'+id+'"'));
        assert.match(q,/top: placement.top/);assert.match(q,/left: placement.left/);
        assert.match(q,/managedTitlePosition: placement.titleMargins/);
        assert.match(q,/geometryStore:root.geometryStore/);
    }
    const adapter=read("widgets/ManagedTopLeftPlacement.qml");
    assert.match(adapter,/return geometryStore.save\(widgetId,/);
    assert.doesNotMatch(adapter,/FileView\s*\{|Process\s*\{|startupReopen\s*=\s*true/);
});

test("new owner-specific exact preset ladders preserve prior strict legacy schema",()=>{
    let doc=policy.initialDocument();
    for(const [id,level] of [["finance","fullscreen"],["tasks","tall"],["time","large"],["forest","full-height"]]){
        const next=policy.put(doc,id,{...snapshot,level});
        assert.ok(next.ok);doc=next.document;
        assert.equal(policy.forOutput(doc,id,"DP-5").level,level);
    }
    assert.equal(policy.put(doc,"prism",{...snapshot,level:"fullscreen"}).reason,"INVALID_RECORD");
    assert.equal(policy.put(doc,"tasks",{...snapshot,level:"fullscreen"}).reason,"INVALID_RECORD");
    assert.equal(policy.put(doc,"forest",{...snapshot,level:"expanded"}).reason,"INVALID_RECORD");
    assert.equal(policy.parse(JSON.stringify(doc)).ok,true);
});

test("Network admits Finance's five independent presets and legacy fixed records",()=>{
 const base={level:"fixed",position:{output:"DP-5",x:17,y:21},positionLocked:true,dimensionLocked:true,keepOpen:false,startupReopen:false};
 let doc=policy.put(policy.initialDocument(),"network",base);assert.ok(doc.ok);assert.deepEqual(plain(doc.document.records.network),base);
 for(const level of ["compact","expanded","tall","large","fullscreen"]){let next=policy.put(doc.document,"network",{...base,level});assert.ok(next.ok);assert.equal(next.document.records.network.level,level);assert.deepEqual(plain(next.document.records.network.position),base.position);assert.equal(next.document.records.network.dimensionLocked,true);}
 assert.equal(policy.put(doc.document,"network",{...base,level:"standard"}).ok,false);
 assert.equal(policy.put(doc.document,"finance",base).ok,false);
});
