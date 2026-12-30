const {test}=require("node:test"), assert=require("node:assert/strict");
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const spatial=vm.createContext({});
vm.runInContext(read("services/tesseract/SpatialRequestPolicy.js").replace(/^\s*\.pragma library\s*/,""),spatial);

test("only selected backend receives valid intent exactly once; no fallback",()=>{
    let calls=0;
    const backend={submit(widget,op,args){calls++;assert.equal(widget,"projector");assert.equal(op,"size");assert.equal(args.level,"large");return true}};
    const result=spatial.dispatch(backend,"projector","size",{level:"large"});
    assert.equal(result.accepted,true);
    assert.equal(result.state,"requested");
    assert.equal(result.nativeConfirmed,false);
    assert.equal(calls,1);
    for(const [id,op,args] of [
        ["other","size",{level:"large"}],["company","move",{output:"DP-1",x:"1",y:2}],
        ["projector","move",{output:"DP-1",x:NaN,y:2}],["projector","preset",{output:"DP-1",horizontal:0.2,vertical:1}],
        ["projector","size",{level:"large",command:"ignored"}],["projector","focus",{}],
        ["projector","reset",{extra:true}],["projector","size",null]
    ]) assert.equal(spatial.dispatch(backend,id,op,args).accepted,false);
    assert.equal(calls,1);
    assert.equal(spatial.dispatch(null,"projector","size",{level:"large"}).reason,"BACKEND_UNAVAILABLE");
    let refused=0;
    assert.equal(spatial.dispatch({submit(){refused++;return false}},"projector","size",{level:"large"}).reason,"OWNER_REFUSED");
    assert.equal(refused,1);
    assert.equal(spatial.dispatch({submit(){throw Error("failure")}},"projector","size",{level:"large"}).reason,"BACKEND_FAILED");
});
test("local adapter targets only enrolled owner and current output",()=>{
    const calls=[];
    const projector={menuOpen:true,screen:{name:"DP-1"},
        requestChassisLevel(l){calls.push(["projector","size",l]);return true},
        requestPosition(x,y){calls.push(["projector","move",x,y]);return true},
        requestPositionPreset(x,y){calls.push(["projector","preset",x,y]);return true},
        resetPosition(){calls.push(["projector","reset"]);return true}};
    const company={menuOpen:true,screen:{name:"DP-1"},requestChassisLevel(l){calls.push(["company","size",l]);return true},requestPosition(x,y){calls.push(["company","move",x,y]);return true},resetPosition(){calls.push(["company","reset"]);return true}};
    const backend=spatial.localBackend(projector,company);
    assert.equal(spatial.dispatch(backend,"company","size",{level:"standard"}).accepted,true);
    assert.equal(spatial.dispatch(backend,"company","move",{output:"DP-1",x:40,y:60}).accepted,true);
    assert.equal(spatial.dispatch(backend,"company","move",{output:"DP-2",x:40,y:60}).accepted,false);
    assert.equal(spatial.dispatch(backend,"company","reset",{}).accepted,true);
    assert.equal(spatial.dispatch(backend,"projector","move",{output:"DP-2",x:2,y:3}).accepted,false);
    assert.equal(spatial.dispatch(backend,"projector","move",{output:"DP-1",x:2,y:3}).accepted,true);
    assert.equal(spatial.dispatch(backend,"projector","preset",{output:"DP-1",horizontal:0.5,vertical:1}).accepted,true);
    assert.equal(spatial.dispatch(backend,"projector","reset",{}).accepted,true);
    projector.menuOpen=false;
    assert.equal(spatial.dispatch(backend,"projector","size",{level:"large"}).accepted,false);
    assert.deepEqual(calls,[["company","size","standard"],["company","move",40,60],["company","reset"],["projector","move",2,3],["projector","preset",0.5,1],["projector","reset"]]);
});
test("actual QML submit wrapper does not bypass an injected refusing router",()=>{
    for(const [widget,file] of [["projector","ProjectorW"],["company","CompanyNetworkW"],["creation-station","CreationStationW"]]){
        const q=read("widgets/"+file+".qml");
        const src=q.slice(q.indexOf("    function submitSpatial("),q.indexOf("\n    }",q.indexOf("    function submitSpatial("))+6);
        let nativeCalls=0,localCalls=0;
        const state={spatialRouter:{request(id,op,args){nativeCalls++;assert.equal(id,widget);return {accepted:false}}},
            SpatialPolicy:spatial,root:{menuOpen:true,requestChassisLevel(){localCalls++;return true}}};
        const submit=Function("state","with(state){"+src+";return submitSpatial;}")(state);
        assert.equal(submit("size",{level:"compact"}),false);
        assert.equal(nativeCalls,1);
        assert.equal(localCalls,0);
        state.spatialRouter=null;
        assert.equal(submit("size",{level:"compact"}),true);
        assert.equal(localCalls,1);
    }
});
test("single shell route, preserved owner guards, no focus or native writer claims",()=>{
    const shell=read("shell.qml"),projector=read("widgets/ProjectorW.qml"),company=read("widgets/CompanyNetworkW.qml"),router=read("services/tesseract/SpatialRequestRouter.qml");
    assert.equal((shell.match(/TesseractBackend\.SpatialRequestRouter\s*\{/g)||[]).length,1);
    assert.equal((shell.match(/spatialRouter: sharedSpatialRouter/g)||[]).length,4);
    assert.match(shell,/registry: sharedWidgetRegistry/);
    assert.match(shell,/owner: projectorWindow/);
    assert.match(shell,/owner: companyNetworkWindow/);
    assert.match(router,/registry.ownerFor\("projector"\)/);
    assert.match(router,/registry.ownerFor\("company"\)/);
    assert.match(router,/registry.ownerFor\("soul"\)/);
    assert.match(router,/readonly property string backendName: "quickshell"/);
    assert.doesNotMatch(router,/Process\s*\{|Timer\s*\{|IpcHandler|stageDirector|onBackendNameChanged/);
    assert.match(projector,/managedTitleDragSubmit: \(operation,args\)=>root\.submitSpatial\(operation,args\)/);
    assert.match(projector,/root.submitSpatial\("preset", \{/);
    assert.match(projector,/root.submitSpatial\("reset", \{\}\)/);
    for(const owner of [projector,company]){
        assert.match(owner,/function requestChassisLevel\(level\)/);
        assert.match(owner,/root.submitSpatial\("size", \{level: level\}\)/);
        assert.match(owner,/return submitSpatial\("size", \{level:/);
    }
});

test("continuous Projector size is a bounded local owner acknowledgement only",()=>{
    const accepted=[];
    const owner={menuOpen:true,requestSizeTick(tick) { accepted.push(tick); return true; }};
    const backend=spatial.localBackend(owner, owner);
    for(const tick of [0,33,48,67,100]) {
        const out=spatial.dispatch(backend,"projector","size_tick",{tick});
        assert.equal(out.accepted,true);
        assert.equal(out.nativeConfirmed,false);
    }
    for(const args of [{tick:-1},{tick:101},{tick:48.5},{tick:"48"},{tick:48,x:120},{}])
        assert.equal(spatial.dispatch(backend,"projector","size_tick",args).accepted,false);
    assert.equal(spatial.dispatch(backend,"company","size_tick",{tick:48}).reason,"UNSUPPORTED_OPERATION");
    owner.menuOpen=false;
    assert.equal(spatial.dispatch(backend,"projector","size_tick",{tick:48}).reason,"OWNER_REFUSED");
    assert.deepEqual(accepted,[0,33,48,67,100]);
});

test("Creation Station has its own exact router identity and no neighbor fallback",()=>{
    const calls=[];
    const wrong={menuOpen:true,screen:{name:"DP-1"},requestPosition(){throw Error("wrong owner")}};
    const creation={menuOpen:true,screen:{name:"DP-1"},
        requestPosition(x,y){calls.push(["move",x,y]);return true},
        requestChassisLevel(level){calls.push(["size",level]);return true},
        requestSizeTick(tick){calls.push(["tick",tick]);return true},
        requestPositionPreset(x,y){calls.push(["preset",x,y]);return true},
        resetPosition(){calls.push(["reset"]);return true}};
    const backend=spatial.localBackend(wrong,wrong,creation);
    for(const [op,args] of [["move",{output:"DP-1",x:420,y:300}],["size",{level:"expanded"}],
        ["size_tick",{tick:48}],["preset",{output:"DP-1",horizontal:1,vertical:0}],["reset",{}]])
        assert.equal(spatial.dispatch(backend,"creation-station",op,args).accepted,true);
    assert.equal(spatial.dispatch(backend,"creation-station","move",{output:"DP-2",x:0,y:0}).accepted,false);
    assert.equal(spatial.dispatch(backend,"music-creation-station","move",{output:"DP-1",x:0,y:0}).accepted,false);
    creation.menuOpen=false;
    assert.equal(spatial.dispatch(backend,"creation-station","move",{output:"DP-1",x:0,y:0}).accepted,false);
    assert.deepEqual(calls,[["move",420,300],["size","expanded"],["tick",48],["preset",1,0],["reset"]]);
    const owner=read("widgets/CreationStationW.qml"), shell=read("shell.qml");
    const mount=shell.slice(shell.indexOf("    CreationStationW {"),shell.indexOf("    MusicCreationStationW {"));
    assert.match(mount,/widgetId: "creation-station"/);
    assert.match(mount,/spatialRouter: sharedSpatialRouter/);
    assert.match(mount,/geometryStore: widgetGeometryStore/);
    assert.doesNotMatch(mount,/projectorWindow/);
    assert.match(owner,/geometryStore.save\("creation-station"/);
    assert.match(owner,/managedTitleDragSubmit: \(operation,args\)=>root\.submitSpatial\(operation,args\)/);
    assert.match(owner,/root.submitSpatial\("preset"/);
    assert.match(owner,/root.submitSpatial\("size_tick"/);
    assert.doesNotMatch(owner,/projectorWindow|Process\s*\{|IpcHandler/);
});

test("Creation Station promoted footprint and bounded monotonic preset curve",()=>{
    const q=read("widgets/CreationStationW.qml");
    assert.match(q,/property string chassisLevel: "expanded"/);
    const start=q.indexOf("    function legacySize(");
    const fn=q.slice(start,q.indexOf("\n    }",start)+6);
    const startStops=q.indexOf("readonly property var sizeStops: {");
    const stops=q.slice(startStops+q.slice(startStops).indexOf("{")+1,q.indexOf("\n    }",startStops));
    const compute=Function("maxWidth","maxHeight",fn+";"+stops);
    const actual=compute(1908,1635);
    assert.deepEqual(actual.map(s=>[s.tick,s.label,s.width,s.height]),[
        [0,"COMPACT",1120,400],[33,"EXPANDED",1440,600],
        [67,"WIDE",1600,700],[100,"LARGE",1760,800]
    ]);
    for(const [w,h] of [[1428,735],[900,400],[1,1]]){
        const rows=compute(w,h);
        for(const row of rows)assert.ok(row.width>=1&&row.width<=w&&row.height>=1&&row.height<=h);
        for(let n=1;n<rows.length;n++)
            assert.ok(rows[n].width>=rows[n-1].width&&rows[n].height>=rows[n-1].height);
    }
    // Persisted semantic preset and lock recovery still belong to the
    // same owner; no default logic bypasses prior explicit saved state.
    assert.match(q,/chassisLevel = savedGeometry.level/);
    assert.match(q,/customSizeTick >= 0 \? ResizeCurve.sample\(customSizeTick,sizeStops\)/);
    assert.match(read("widgets/MusicCreationStationW.qml"),/implicitHeight: Math.max\(1, Math.min\(260,/);
});

test("Soul spatial request is exact independent owner, not Projector",()=>{
    const calls=[];const wrong={menuOpen:true,requestPosition:()=>{throw Error("wrong owner")}},soul={menuOpen:true,screen:{name:"DP-5"},requestPosition:(x,y)=>{calls.push([x,y]);return true}};
    const backend=spatial.localBackend(wrong,wrong,wrong,soul);
    assert.equal(spatial.dispatch(backend,"soul","move",{output:"DP-5",x:100,y:200}).accepted,true);
    assert.equal(spatial.dispatch(backend,"soul","move",{output:"DP-6",x:100,y:200}).accepted,false);
    assert.deepEqual(calls,[[100,200]]);
});
