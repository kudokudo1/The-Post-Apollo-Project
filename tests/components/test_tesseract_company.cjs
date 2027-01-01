const {test}=require("node:test"), assert=require("node:assert/strict");
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const q=read("widgets/CompanyNetworkW.qml");
const policy=vm.createContext({});
vm.runInContext(read("widgets/CompanyChassisPolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
test("Company retains actual three dimensions and boundary behavior",()=>{
    assert.deepEqual(Array.from(policy.levels),["compact","standard","fullscreen"]);
    for(const [level,w,h] of [["compact",640,490],["standard",1000,700],["fullscreen",1920,1080]]){
        const f=policy.frame(level,1920,1080,12,9,12);
        assert.equal(f.width+24,w);
        assert.equal(f.height+21,h);
    }
    assert.equal(policy.step("compact",-1),"compact");
    assert.equal(policy.step("fullscreen",1),"fullscreen");
});
test("actual owner size handlers reject invalid and closed requests",()=>{
    const src=q.slice(q.indexOf("    function requestChassisLevel("),q.indexOf("    onMenuOpenChanged:"));
    const state={menuOpen:true,chassisLevel:"standard",CompanyChassisPolicy:policy,placement:{ready:true,dimensionLocked:false}};
    const api=Function("state","with(state){"+src+";return {requestChassisLevel,expandChassis,collapseChassis};}")(state);
    state.submitSpatial = (op, args) => op === "size" && api.requestChassisLevel(args.level);
    assert.equal(api.expandChassis(),true);
    assert.equal(state.chassisLevel,"fullscreen");
    assert.equal(api.expandChassis(),true);
    assert.equal(state.chassisLevel,"fullscreen");
    assert.equal(api.collapseChassis(),true);
    assert.equal(state.chassisLevel,"standard");
    assert.equal(api.requestChassisLevel("compact"),true);
    assert.equal(api.requestChassisLevel("invalid"),false);
    state.placement.dimensionLocked=true;
    assert.equal(api.expandChassis(),false);
    state.placement.dimensionLocked=false;
    state.placement.ready=false;
    assert.equal(api.expandChassis(),false);
    state.placement.ready=true;
    state.menuOpen=false;
    assert.equal(api.expandChassis(),false);
    assert.equal(state.chassisLevel,"compact");
});
test("Company managed shared menu uses exact placement owner and preserves native map owner",()=>{
    assert.equal((q.match(/ResizeCubeButton\s*\{/g)||[]).length,0);
    assert.doesNotMatch(q,/\b(?:ResizeButton|TesseractMenu|CrossCloseButton)\s*\{/);
    assert.match(q,/managed: true/);
    assert.match(q,/if \(!companyFrame.dismissMenus\(\)\) root.menuOpen = false/);
    assert.match(q,/currentSize: root.chassisLevel/);
    assert.match(q,/onManagedSizeRequested: level => root.submitSpatial\("size", \{level: level\}\)/);
    // Company now owns its independent placement, locks and optional persistence.
    // Capability is derived from the admitted placement owner, not unconditional.
    assert.match(q,/geometryReady: placement.ready/);
    assert.match(q,/positionSupported: placement.movable/);
    assert.match(q,/managedTitleDragSubmit: \(operation,args\)=>root.submitSpatial\(operation,args\)/);
    assert.match(q,/lockSupported: true/);
    assert.match(q,/positionLocked: placement.positionLocked/);
    assert.match(q,/dimensionLocked: placement.dimensionLocked/);
    assert.match(q,/onManagedLocksRequested: \(position,dimensions\)=>placement.locks\(position,dimensions\)/);
    assert.match(q,/persistenceSupported: !!root.geometryStore/);
    assert.match(q,/persistenceAvailable: placement.saveAvailable/);
    assert.match(q,/onManagedGeometrySaveRequested: replace=>placement.save\(replace\)/);
    assert.doesNotMatch(q,/positionSupported: true|persistenceSupported: true|lifecycleSupported: true/);
    assert.match(q,/active: root.coverageLoaded/);
    assert.match(q,/bridgeEnabled: root.vectorBridgeOptIn/);
    assert.match(q,/onManagedCloseRequested: root.menuOpen = false/);
    assert.match(q,/parent: companyFrame.managedBodyHost/);
    assert.match(q,/managedHeaderIdentity: Component/);
    assert.match(q,/managedHeaderExtras: Component/);
    assert.match(q,/companyFrame.reloadAvailable && coverageLoader.item/);
    const chrome=read("components/WidgetChrome.qml");
    // #4997/#5006 local Control Tray optics own their actions instead of
    // sending ordinary window resize requests. Company remains a standard host.
    const frame=read("components/WindowPanelFrame.qml");
    assert.doesNotMatch(q,/managedContextControlsHost:/);
    assert.match(frame,/property Item managedContextControlsHost: null/);
    assert.match(frame,/contextualControlsHost: panelFrame\.managedContextControlsHost/);
    assert.match(chrome,/useLocalTrayTools: contextualControlsHost\?\.localPopupActions === true/);
    assert.match(chrome,/managementEnabled: !root\.useLocalTrayTools/);
    const stepHandler=chrome.match(/onResizeStepRequested: (delta => \{[^}]+\})/);
    assert.ok(stepHandler);
    const requests=[];
    const root={useLocalTrayTools:false,stepSize:delta=>requests.push(delta)};
    const dispatch=Function("root","return ("+stepHandler[1]+");")(root);
    dispatch(1); dispatch(-1);
    assert.deepEqual(requests,[1,-1]);
    root.useLocalTrayTools=true;
    dispatch(1); dispatch(-1);
    assert.deepEqual(requests,[1,-1],"tray gestures must not resize the standard chassis");
    assert.match(chrome,/onSizeRequested: level => root.requestSize\(level\)/);
});
