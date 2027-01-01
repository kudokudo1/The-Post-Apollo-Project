const {test}=require("node:test"), assert=require("node:assert/strict");
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const read=p=>fs.readFileSync(path.join(__dirname,"../..",p),"utf8");
const policy=vm.createContext({});
vm.runInContext(read("services/tesseract/SpatialWidgetRegistryPolicy.js").replace(/^\s*\.pragma library\s*/,""),policy);
const plain=v=>JSON.parse(JSON.stringify(v));
function panel(){
    return {menuOpen:true,visible:true,screen:{name:"DP-2",x:-1920,y:0,width:1920,height:1080},
        anchors:{left:true,top:false,right:false,bottom:true},
        margins:{left:40,right:0,top:0,bottom:60},width:456,height:800};
}
test("live owner changes, negative output origin, closed and hidden distinction",()=>{
    const w=panel();
    const observe=()=>plain(policy.observe("projector","PROJECTOR",w,"layer"));
    let row=observe();
    assert.deepEqual(row.rect,{x:-1880,y:220,width:456,height:800});
    assert.deepEqual(row.outputRect,{x:-1920,y:0,width:1920,height:1080});
    assert.equal(row.source,"requested");
    w.margins.left=400; w.margins.bottom=100; w.width=500; w.height=700;
    row=observe();
    assert.deepEqual(row.rect,{x:-1520,y:280,width:500,height:700});
    w.screen={name:"DP-1",x:0,y:-1080,width:1920,height:1080};
    assert.equal(observe().output,"DP-1");
    assert.equal(observe().rect.y,-800);
    w.visible=false;
    assert.equal(observe().open,true);
    assert.equal(observe().visible,false);
    assert.equal(observe().rect,null);
    w.menuOpen=false; w.visible=true;
    assert.equal(observe().open,false);
    assert.equal(observe().rect,null);
    w.menuOpen=true;w.screen=null;
    assert.equal(observe().source,"unavailable");
});
test("invalid geometry and independent Social mirror do not invent native placement",()=>{
    const w=panel();
    w.margins.left=NaN;
    assert.equal(policy.observe("new-widget","NEW",w,"layer").rect,null);
    assert.equal(policy.observe("new-widget","NEW",w,"unknown").rect,null);
    w.sharedPositionReady=true;w.sharedPanelX=42;w.sharedPanelY=-50;
    w.sharedPanelWidth=800;w.sharedPanelHeight=600;
    const row=plain(policy.observe("social","SOCIAL",w,"social"));
    assert.deepEqual(row.rect,{x:42,y:-50,width:800,height:600});
    assert.equal(row.source,"owner-reported");
    assert.equal(row.output,"");
    w.sharedPanelX=75;
    assert.equal(policy.observe("social","SOCIAL",w,"social").rect.x,75);
    w.sharedPositionReady=false;
    assert.equal(policy.observe("social","SOCIAL",w,"social").rect,null);
});
test("registry enrolls arbitrary future widget and refuses ambiguous exact owner",()=>{
    const q=read("services/tesseract/SpatialWidgetRegistry.qml");
    const src=q.slice(q.indexOf("    function enroll("),q.lastIndexOf("}"));
    const state={entries:[],Policy:policy};
    const api=Function("state","with(state){"+src+";return {enroll,remove,ownerFor};}")(state);
    const a={widgetId:"new-widget",displayName:"NEW",owner:panel()};
    Object.defineProperty(a,"observation",{get(){return policy.observe(a.widgetId,a.displayName,a.owner,"layer")}});
    const b={widgetId:"new-widget",displayName:"DUPLICATE",owner:panel()};
    assert.equal(api.enroll(a),true);
    assert.equal(api.enroll(a),false);
    assert.equal(api.enroll({widgetId:"bad id"}),false);
    assert.equal(api.ownerFor("new-widget"),a.owner);
    assert.equal(policy.rows(state.entries)[0].rect.x,-1880);
    a.owner.margins.left=400;
    assert.equal(policy.rows(state.entries)[0].rect.x,-1520);
    assert.equal(api.enroll(b),true);
    assert.equal(api.ownerFor("new-widget"),null);
    assert.equal(policy.rows(state.entries)[0].source,"ambiguous");
    api.remove(b);
    assert.equal(api.ownerFor("new-widget"),a.owner);
    api.remove(a);
    assert.equal(api.ownerFor("new-widget"),null);
    assert.equal(state.entries.length,0);
});
test("single mount registration feeds read-only Atlas and existing dispatch",()=>{
    const shell=read("shell.qml"), reg=read("services/tesseract/SpatialWidgetRegistration.qml"),
          registry=read("services/tesseract/SpatialWidgetRegistry.qml"),
          router=read("services/tesseract/SpatialRequestRouter.qml"),
          projector=read("widgets/ProjectorW.qml"), help=read("widgets/PrismHelpContent.qml"),
          atlas=read("widgets/PrismWidgetAtlas.qml");
    assert.equal((shell.match(/TesseractBackend\.SpatialWidgetRegistry\s*\{/g)||[]).length,1);
    // QML accepts both semicolon-delimited and newline-delimited properties.
    // Include actual Trash and Power utility owners, not only *W window names.
    const mounts=[...shell.matchAll(/TesseractBackend\.SpatialWidgetRegistration\s*\{\s*registry:\s*sharedWidgetRegistry[;\s]+owner:\s*(\w+(?:\.window)?)[;\s]+widgetId:\s*"([^"]+)"/g)];
    const widgetMounts=[...shell.matchAll(/^\s*(?:\w+W|Trash|Power)\s*\{\s*id:\s*(\w+)\b/gm)];
    assert.ok(widgetMounts.length >= 15);
    const lazyFinance=mounts.filter(m=>m[1]==="financeWidgetHost.window" && m[2]==="finance");
    assert.equal(lazyFinance.length,1);
    assert.match(shell,/LazyWidgetHost\s*\{\s*id: financeWidgetHost\s*widgetId: "finance"\s*asynchronousFirstOpen: true\s*component: Component\s*\{\s*FinanceW\s*\{\s*id: financeWindow/);
    assert.deepEqual(mounts.map(m=>m===lazyFinance[0]?"financeWindow":m[1]).sort(),widgetMounts.map(m=>m[1]).sort());
    assert.equal(new Set(mounts.map(m=>m[1])).size,mounts.length);
    assert.equal(new Set(mounts.map(m=>m[2])).size,mounts.length);
    for (const [owner,id] of [["sharedNetworkWindow","network"],["trashWindow","trash"],["powerDockOwner","power"]])
        assert.equal(mounts.filter(m=>m[1]===owner&&m[2]===id).length,1);
    // AppControl is separately incubated, but owns exactly one actual mount.
    const appMount=read("widgets/AppControlShellMount.qml");
    assert.match(appMount,/SpatialWidgetRegistration\s*\{[\s\S]*?owner: appControlWindow\s+widgetId: "appcontrol"/);
    for(const m of mounts) assert.ok(shell.includes("id: "+m[1].split(".")[0]+"\n"));
    assert.match(reg,/Component.onCompleted: if \(registry\) registry.enroll\(entry\)/);
    assert.match(reg,/Component.onDestruction: if \(registry\) registry.remove\(entry\)/);
    assert.match(reg,/readonly property var observation: Policy.observe\(widgetId,displayName,owner,geometryMode\)/);
    assert.match(registry,/readonly property var rows: Policy.rows\(entries\)/);
    assert.match(router,/registry.ownerFor\("projector"\)/);
    assert.match(projector,/item\.widgetRegistry = Qt\.binding\(\(\) => root\.widgetRegistry\)/);
    assert.match(help,/labelText: "WIDGETS"/);
    assert.match(help,/rows: help.showWidgets && help.widgetRegistry \? help.widgetRegistry.rows : \[\]/);
    assert.match(atlas,/NOT NATIVE PLACEMENT PROOF/);
    assert.doesNotMatch(atlas+registry+reg,/\b(?:Timer|Process|IpcHandler|FileView)\s*\{/);
});
