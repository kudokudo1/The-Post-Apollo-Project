const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const policy=vm.createContext({});
const title=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/WidgetTitleDragPolicy.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),title);
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/WidgetPositionPolicy.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),policy);
const resolve=(a,f,p)=>JSON.parse(JSON.stringify(policy.resolve(a,f,p)));
const margins=(o,a,f,p)=>JSON.parse(JSON.stringify(policy.leftBottomMargins(o,a,f,p)));
const output={x:0,y:0,width:1920,height:1080};
const usable={x:0,y:80,width:1920,height:915};
const panel={width:456,height:811};
test("interior placement remains exact",()=>assert.deepEqual(resolve(usable,panel,{x:300,y:100}),{ok:true,x:300,y:100,clamped:false}));
test("all four edges clamp; top and bottom dock reserves stay clear",()=>{
    assert.deepEqual(resolve(usable,panel,{x:-500,y:-500}),{ok:true,x:0,y:80,clamped:true});
    assert.deepEqual(resolve(usable,panel,{x:9999,y:9999}),{ok:true,x:1464,y:184,clamped:true});
});
test("left/bottom anchors derive from whole footprint, not visible frame",()=>{
    assert.deepEqual(margins(output,usable,panel,{x:300,y:100}),{ok:true,x:300,y:100,clamped:false,left:300,bottom:169});
    assert.equal(margins(output,usable,panel,{x:9999,y:9999}).bottom,85);
});
test("oversized and malformed requests never yield margins",()=>{
    for(const f of [{width:1921,height:10},{width:1,height:916}])
        assert.deepEqual(resolve(usable,f,{x:1,y:1}),{ok:false,reason:"surface-too-large"});
    for(const p of [null,{x:NaN,y:0},{x:0,y:Infinity},{x:"1",y:0}])
        assert.deepEqual(resolve(usable,panel,p),{ok:false,reason:"invalid-geometry"});
    assert.deepEqual(resolve(usable,{width:0,height:1},{x:0,y:0}),{ok:false,reason:"invalid-geometry"});
    assert.deepEqual(margins(output,{...usable,height:1080},panel,{x:0,y:0}),{ok:false,reason:"invalid-usable-area"});
});
test("resizing revalidates placement without changing requested coordinates",()=>{
    const requested={x:1500,y:600};
    const small=resolve(usable,{width:100,height:100},requested);
    const large=resolve(usable,panel,requested);
    assert.equal(small.x,1500); assert.equal(small.y,600);
    assert.equal(large.x,1464); assert.equal(large.y,184);
    assert.deepEqual(requested,{x:1500,y:600});
});
test("every resolved footprint is contained across varied output sizes",()=>{
    for(const w of [320,800,1920,2560]) for(const h of [240,720,1080,1440])
      for(const x of [-100,0,333,9999]) for(const y of [-100,0,333,9999]){
        const a={x:5,y:20,width:w-10,height:h-60};
        const f={width:Math.floor(a.width/2),height:Math.floor(a.height/2)};
        const p=resolve(a,f,{x,y});
        assert.ok(p.ok && p.x>=a.x && p.y>=a.y && p.x+f.width<=a.x+a.width && p.y+f.height<=a.y+a.height);
      }
});
test("offset usable rectangles and exact fit",()=>{
    assert.deepEqual(resolve({x:25,y:40,width:100,height:200},{width:100,height:200},{x:0,y:0}),{ok:true,x:25,y:40,clamped:true});
});

test("Prism binds both actual margins to owner-resolved placement",()=>{
    const qml=fs.readFileSync(path.join(__dirname,"../../widgets/PrismW.qml"),"utf8");
    assert.match(qml,/import "WidgetPositionPolicy\.js" as WidgetPositionPolicy/);
    assert.match(qml,/bottom: root\.positionBottom\s+left: root\.positionLeft/);
    assert.match(qml,/manualPositionActive \? resolvedPosition\.left : defaultLeftMargin/);
    assert.match(qml,/manualPositionActive \? resolvedPosition\.bottom : defaultBottomMargin/);
    assert.match(qml,/requestedPosition\.output === root\.screen\.name/);
    assert.match(qml,/width: implicitWidth, height: implicitHeight/);
    assert.match(qml,/positionOutput\.height - positionTopReserve - defaultBottomMargin/);
    assert.match(qml,/if \(!result\.ok\) return false;\s*requestedPosition = requested/);
});
test("Prism and managed windows share one title-only release gesture",()=>{
    const qml=fs.readFileSync(path.join(__dirname,"../../widgets/PrismW.qml"),"utf8");
    const drag=qml.slice(qml.indexOf("WidgetTitleDrag {"),qml.indexOf("// Exact operator order"));
    assert.match(drag,/anchors\.fill: prismTitleText/);
    assert.match(drag,/enabled: root\.menuOpen && !root\.tesseractOpen/);
    assert.match(drag,/snapshotReader:\(\)=>root\.positionDragSnapshot\(\)/);
    assert.match(drag,/submitter:\(operation,args\)=>root\.submitSpatial\(operation,args\)/);
    const shared=fs.readFileSync(path.join(__dirname,"../../components/WidgetTitleDrag.qml"),"utf8");
    assert.match(shared,/onCanceled:start=null/);assert.match(shared,/onEnabledChanged:if\(!enabled\)start=null/);
    assert.match(shared,/onReleased: mouse=>/);assert.match(shared,/TitleDrag\.resolve\(captured,snapshotReader\(\)/);
    assert.doesNotMatch(shared,/onPositionChanged|drag\.target/);
    const chrome=fs.readFileSync(path.join(__dirname,"../../components/WidgetChrome.qml"),"utf8");
    assert.match(chrome,/parent: titleSlot\.visible \? titleSlot : defaultHeading/);
    const frame=fs.readFileSync(path.join(__dirname,"../../components/WindowPanelFrame.qml"),"utf8");
    assert.match(frame,/TitleDrag\.freeze\(geometryOutputName,geometryOutput,geometryArea,geometryFootprint,managedTitlePosition\)/);
    for(const name of ["ProjectorW","CreationStationW","SoulW","TomographW"]){
        const owner=fs.readFileSync(path.join(__dirname,"../../widgets/"+name+".qml"),"utf8");
        assert.match(owner,/managedTitlePosition:/);assert.match(owner,/managedTitleDragSubmit:/);
    }
});

test("title release freezes exact output, area, footprint and margins; no small move or stale reset",()=>{
    const start=title.freeze("HEADLESS-1",output,usable,panel,{left:300,bottom:169});
    assert.ok(start);const stable=JSON.parse(JSON.stringify(start));
    assert.equal(title.resolve(start,stable,5,5,"left"),null);
    assert.deepEqual(JSON.parse(JSON.stringify(title.resolve(start,stable,-80,-25,"left"))),
        {operation:"move",args:{output:"HEADLESS-1",x:220,y:75}});
    assert.deepEqual(JSON.parse(JSON.stringify(title.resolve(start,stable,0,0,"right"))),{operation:"reset",args:{}});
    assert.equal(title.resolve(start,stable,10,0,"right"),null);
    for(const patch of [{output:"HEADLESS-2"},{screenWidth:1000},{areaY:100},{areaWidth:1800},{width:457},{left:301},{bottom:168}]){
        assert.equal(title.resolve(start,{...stable,...patch},50,50,"left"),null);
        assert.equal(title.resolve(start,{...stable,...patch},0,0,"right"),null);
    }
    assert.equal(title.resolve(start,null,30,30,"left"),null);
    assert.equal(title.freeze("HEADLESS-1",output,usable,{width:2000,height:1},{left:0,bottom:0}),null);
    assert.equal(title.resolve(start,stable,Infinity,0,"left"),null);
});
test("nine position presets use available travel and reject invalid input",()=>{
    for(const x of [0,0.5,1]) for(const y of [0,0.5,1]){
        const p=JSON.parse(JSON.stringify(policy.preset(usable,panel,x,y)));
        assert.ok(p.ok);
        assert.equal(p.x,Math.round(usable.x+(usable.width-panel.width)*x));
        assert.equal(p.y,Math.round(usable.y+(usable.height-panel.height)*y));
    }
    assert.equal(policy.preset(usable,panel,0.1,1).reason,"invalid-preset");
    assert.equal(policy.preset(usable,{width:2000,height:10},0,0).reason,"surface-too-large");
    assert.equal(policy.preset(null,panel,0,0).reason,"invalid-geometry");
    assert.equal(policy.preset({x:20,y:30,width:100,height:100},{width:100,height:100},1,1).x,20);
});

test("Prism owner enforces independent locks for every geometry mutation",()=>{
    const qml=fs.readFileSync(path.join(__dirname,"../../widgets/PrismW.qml"),"utf8");
    // Execute the actual owner function bodies, with only QML state/bindings
    // supplied by a fixture. This does not simulate the Wayland compositor.
    const src=qml.slice(qml.indexOf("    function requestPosition("),qml.indexOf("    implicitWidth:"));
    const declarations=src.replace(/    readonly property bool positionPresetAvailable:[\s\S]*?(?=    function requestPositionPreset)/,"");
    const state={
        menuOpen:true,tesseractOpen:true,geometryReady:true,positionLocked:false,dimensionLocked:false,
        requestedPosition:null,positionLeft:300,positionBottom:169,
        usableScreenHeight:1080,implicitHeight:811,implicitWidth:456,
        positionOutput:output,positionArea:usable,positionFootprint:panel,
        positionPresetAvailable:true,root:{screen:{name:"DP-test",width:1920,height:1080}},
        WidgetPositionPolicy:policy,TitleDrag:title,chassisLevel:"compact",
        TasksChassisPolicy:{levels:["compact","expanded","large"],step(l,d){
            return this.levels[Math.max(0,Math.min(2,this.levels.indexOf(l)+d))];
        }}
    };
    const api=Function("state","with(state){"+declarations+
        ";return {requestPosition,resetPosition,setGeometryLocks,requestPositionPreset,positionDragSnapshot,requestChassisLevel,expandChassis,collapseChassis};}")(state);
    state.submitSpatial = (op, args) => op === "size" && api.requestChassisLevel(args.level);
    assert.equal(api.setGeometryLocks(true,false),true);
    assert.deepEqual(state.requestedPosition,{x:300,y:100,output:"DP-test"});
    assert.equal(api.requestPosition(500,120),false);
    assert.equal(api.requestPositionPreset(1,1),false);
    assert.equal(api.resetPosition(),false);
    state.tesseractOpen=false;
    assert.equal(api.positionDragSnapshot(),null);
    assert.equal(api.expandChassis(),true);
    assert.equal(state.chassisLevel,"expanded");
    state.tesseractOpen=true;
    assert.equal(api.setGeometryLocks(false,true),true);
    assert.equal(api.requestPosition(400,120),true);
    assert.equal(api.requestChassisLevel("large"),false);
    assert.equal(api.expandChassis(),false);
    assert.equal(api.collapseChassis(),false);
    assert.equal(state.chassisLevel,"expanded");
    assert.equal(api.setGeometryLocks(true,true),true);
    assert.equal(api.requestPosition(20,80),false);
    assert.equal(api.requestChassisLevel("compact"),false);
    assert.equal(api.setGeometryLocks(false,false),true);
    assert.equal(api.resetPosition(),true);
    assert.equal(state.requestedPosition,null);
    assert.equal(api.requestChassisLevel("large"),true);
    assert.equal(api.requestChassisLevel("invalid"),false);
    state.root.screen=null;
    assert.equal(api.setGeometryLocks(true,true),false);
    assert.equal(state.positionLocked,false);
    assert.equal(state.dimensionLocked,false);
    state.menuOpen=false;
    assert.equal(api.setGeometryLocks(false,true),false);
});

test("native Social title invokes its real seat only in local or exact V2 pair context",()=>{
    const frame=fs.readFileSync(path.join(__dirname,"../../components/WindowPanelFrame.qml"),"utf8");
    const grip=fs.readFileSync(path.join(__dirname,"../../components/WidgetTitleDrag.qml"),"utf8");
    const social=fs.readFileSync(path.join(__dirname,"../../widgets/messanger/MessagingW.qml"),"utf8");
    assert.match(frame,/managedNativeTitleDragSupported: !managedPositionTitleDragSupported&&managedNativeTitleMoveAvailable/);
    assert.match(grip,/acceptedButtons:typeof nativeMoveStarter===\"function\"\?Qt.LeftButton/);
    assert.match(grip,/if\(mouse.button!==Qt.LeftButton\|\|nativeMoveStarter\(\)!==true\)mouse.accepted=false/);
    assert.match(social,/managedNativeTitleMoveAvailable:messagingWindow.nativeHeaderMoveReady/);
    assert.match(social,/nativeHeaderMoveReady: menuOpen && socialReady && sharedPositionReady\s*&& \(\(messagingContent.nativeChromeActive && !headerBusy && !externalSelected\)\s*\|\| \(externalHeaderVisible && headerContextReady\s*&& headerOwner.phase === "ACTIVE" && !headerOwner.leaving\)\s*\|\| browserHeaderVisible \|\| desktopHeaderVisible\)/);
    assert.match(social,/browserHeaderVisible: menuOpen && xSelected && browserHeaderReserve===56\s*&& xReady && xDocked && browserExactConId>0 && !headerBusy\s*&& !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen/);
    assert.match(social,/desktopHeaderVisible: menuOpen && providerDesktopManaged && desktopHeaderReserve===56\s*&& desktopReady && desktopDocked && desktopExactConId>0 && !headerBusy\s*&& !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen/);
    assert.match(social,/if\(!nativeHeaderMoveReady\)return false/);
    const start=social.indexOf("function requestNativeHeaderMove()");
    const snippet=social.slice(start,social.indexOf("function initializeSharedPosition",start));
    assert.match(snippet,/nativeWindow.startSystemMove\(\)===true/);
    assert.doesNotMatch(snippet,/swaymsg|Process|requestedPosition\s*=/);
});

test("top dock default follows actual launcher center and clamps whole footprint",()=>{
    const a={x:0,y:0,width:1920,height:1010},f={width:688,height:510};
    const find=(face,same=true)=>JSON.parse(JSON.stringify(policy.topDockOrigin(a,f,face,same)));
    assert.deepEqual(find({x:1000,y:8,width:200,height:50}),{ok:true,x:756,y:0,clamped:false});
    assert.deepEqual(find({x:10,y:8,width:120,height:50}),{ok:true,x:0,y:0,clamped:true});
    assert.deepEqual(find({x:1780,y:8,width:100,height:50}),{ok:true,x:1232,y:0,clamped:true});
    assert.equal(find({x:1000,y:8,width:200,height:50},false).x,1220);
    assert.equal(find({x:-20,y:8,width:100,height:50}).x,0);
    const small=policy.topDockOrigin({x:0,y:0,width:300,height:270},{width:300,height:270},{x:240,y:0,width:60,height:50},true);
    assert.equal(small.x,0);assert.equal(small.y,0);assert.ok(small.ok);
});
