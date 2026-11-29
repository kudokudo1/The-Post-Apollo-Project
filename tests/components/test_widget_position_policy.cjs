const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const policy=vm.createContext({});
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
test("Prism movement is title-only, explicit and release-only",()=>{
    const qml=fs.readFileSync(path.join(__dirname,"../../widgets/PrismW.qml"),"utf8");
    const drag=qml.slice(qml.indexOf("id: prismPositionDrag"),qml.indexOf("// Exact operator order"));
    assert.match(drag,/anchors\.fill: prismTitleText/);
    assert.match(drag,/enabled: root\.menuOpen && !root\.tesseractOpen/);
    assert.match(drag,/onCanceled: start = null/);
    assert.match(drag,/onEnabledChanged: if \(!enabled\) start = null/);
    assert.match(drag,/onReleased: function\(mouse\)/);
    assert.match(drag,/if \(!root\.positionDragStillCurrent\(captured\)\) return/);
    assert.match(drag,/mouse\.button === Qt\.LeftButton && moved/);
    assert.match(drag,/captured\.screenHeight - captured\.bottom - captured\.height \+ dy/);
    assert.match(drag,/mouse\.button === Qt\.RightButton && !moved\) root\.submitSpatial\("reset", \{\}\)/);
    assert.doesNotMatch(drag,/onPositionChanged|drag\.target/);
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
        WidgetPositionPolicy:policy,chassisLevel:"compact",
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
