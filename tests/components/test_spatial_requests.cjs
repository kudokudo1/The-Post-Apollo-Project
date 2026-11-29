const {test}=require("node:test"), assert=require("node:assert/strict");
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const spatial=vm.createContext({});
vm.runInContext(read("services/tesseract/SpatialRequestPolicy.js").replace(/^\s*\.pragma library\s*/,""),spatial);

test("only selected backend receives valid intent exactly once; no fallback",()=>{
    let calls=0;
    const backend={submit(widget,op,args){calls++;assert.equal(widget,"prism");assert.equal(op,"size");assert.equal(args.level,"large");return true}};
    const result=spatial.dispatch(backend,"prism","size",{level:"large"});
    assert.equal(result.accepted,true);
    assert.equal(result.state,"requested");
    assert.equal(result.nativeConfirmed,false);
    assert.equal(calls,1);
    for(const [id,op,args] of [
        ["other","size",{level:"large"}],["company","move",{output:"DP-1",x:1,y:2}],
        ["prism","move",{output:"DP-1",x:NaN,y:2}],["prism","preset",{output:"DP-1",horizontal:0.2,vertical:1}],
        ["prism","size",{level:"large",command:"ignored"}],["prism","focus",{}],
        ["prism","reset",{extra:true}],["prism","size",null]
    ]) assert.equal(spatial.dispatch(backend,id,op,args).accepted,false);
    assert.equal(calls,1);
    assert.equal(spatial.dispatch(null,"prism","size",{level:"large"}).reason,"BACKEND_UNAVAILABLE");
    let refused=0;
    assert.equal(spatial.dispatch({submit(){refused++;return false}},"prism","size",{level:"large"}).reason,"OWNER_REFUSED");
    assert.equal(refused,1);
    assert.equal(spatial.dispatch({submit(){throw Error("failure")}},"prism","size",{level:"large"}).reason,"BACKEND_FAILED");
});
test("local adapter targets only enrolled owner and current output",()=>{
    const calls=[];
    const prism={menuOpen:true,screen:{name:"DP-1"},
        requestChassisLevel(l){calls.push(["prism","size",l]);return true},
        requestPosition(x,y){calls.push(["prism","move",x,y]);return true},
        requestPositionPreset(x,y){calls.push(["prism","preset",x,y]);return true},
        resetPosition(){calls.push(["prism","reset"]);return true}};
    const company={menuOpen:true,requestChassisLevel(l){calls.push(["company","size",l]);return true}};
    const backend=spatial.localBackend(prism,company);
    assert.equal(spatial.dispatch(backend,"company","size",{level:"standard"}).accepted,true);
    assert.equal(spatial.dispatch(backend,"prism","move",{output:"DP-2",x:2,y:3}).accepted,false);
    assert.equal(spatial.dispatch(backend,"prism","move",{output:"DP-1",x:2,y:3}).accepted,true);
    assert.equal(spatial.dispatch(backend,"prism","preset",{output:"DP-1",horizontal:0.5,vertical:1}).accepted,true);
    assert.equal(spatial.dispatch(backend,"prism","reset",{}).accepted,true);
    prism.menuOpen=false;
    assert.equal(spatial.dispatch(backend,"prism","size",{level:"large"}).accepted,false);
    assert.deepEqual(calls,[["company","size","standard"],["prism","move",2,3],["prism","preset",0.5,1],["prism","reset"]]);
});
test("actual QML submit wrapper does not bypass an injected refusing router",()=>{
    for(const [widget,file] of [["prism","PrismW"],["company","CompanyNetworkW"]]){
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
    const shell=read("shell.qml"),prism=read("widgets/PrismW.qml"),company=read("widgets/CompanyNetworkW.qml"),router=read("services/tesseract/SpatialRequestRouter.qml");
    assert.equal((shell.match(/TesseractBackend\.SpatialRequestRouter\s*\{/g)||[]).length,1);
    assert.equal((shell.match(/spatialRouter: sharedSpatialRouter/g)||[]).length,2);
    assert.match(shell,/registry: sharedWidgetRegistry/);
    assert.match(shell,/owner: prismWindow/);
    assert.match(shell,/owner: companyNetworkWindow/);
    assert.match(router,/registry.ownerFor\("prism"\)/);
    assert.match(router,/registry.ownerFor\("company"\)/);
    assert.match(router,/readonly property string backendName: "quickshell"/);
    assert.doesNotMatch(router,/Process\s*\{|Timer\s*\{|IpcHandler|stageDirector|onBackendNameChanged/);
    assert.match(prism,/root.submitSpatial\("move", \{output: captured.output/);
    assert.match(prism,/root.submitSpatial\("preset", \{/);
    assert.match(prism,/root.submitSpatial\("reset", \{\}\)/);
    for(const owner of [prism,company]){
        assert.match(owner,/function requestChassisLevel\(level\)/);
        assert.match(owner,/root.submitSpatial\("size", \{level: level\}\)/);
        assert.match(owner,/return submitSpatial\("size", \{level:/);
    }
});
