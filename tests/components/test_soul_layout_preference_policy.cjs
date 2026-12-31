const assert=require('node:assert/strict'),p=require('../../widgets/SoulLayoutPreferencePolicy.js')
const clone=x=>JSON.parse(JSON.stringify(x))
const defaults={
 version:6,toolRows:p.defaultToolRows(),
 placements:{'upper-1':['artboard','settings','pen','help'],'upper-2':[],'left-outer':[],'left-inner':[],'right-inner':[],'right-outer':[]},
 visibility:{'upper-1':true,'upper-2':true,'left-outer':true,'left-inner':true,'right-inner':true,'right-outer':true},
 extents:{'upper-1':26,'upper-2':22,'left-outer':40,'left-inner':48,'right-inner':48,'right-outer':28},
 panePlacements:{'upper-1':[],'upper-2':[],'left-outer':[1],'left-inner':[2,3,7,8,4],'right-inner':[5,6],'right-outer':[]},
 paneVisibility:{1:true,2:true,3:true,4:true,5:true,6:true,7:true,8:true},
 paneWeights:{1:1000,2:500,3:250,4:250,5:250,6:750,7:200,8:160},
 paneExtents:{1:480,2:null,3:null,4:null,5:null,6:null,7:null,8:null},
 paneModes:{1:1,2:1,3:1,4:1,5:1,6:1,7:1,8:1},paneGroups:[],snapRail:p.defaultSnapRail(),snapGrid:p.defaultSnapGrid(),
 scrollbarModes:{vertical:'always',horizontal:'always'},hideSingleTab:false,autoHideTabs:false,pane6ListScrollbarMode:'overflow',boundaryLocks:{},workspaceBackground:{mode:'grid'},workspaceIssEnabled:false
}
const a=clone(defaults);a.extents['upper-2']=100;a.extents['left-inner']=180;a.visibility['right-outer']=false
a.placements['upper-1']=['settings','artboard'];a.placements['right-inner']=['help'];a.placements['upper-2']=[]
a.panePlacements['left-inner']=[7,8,4,2];a.paneVisibility[7]=false;a.paneVisibility[8]=false;a.panePlacements['upper-2']=[3];a.paneVisibility[5]=false
a.paneExtents[3]=225;a.paneExtents[4]=198;a.paneModes[3]=2;a.paneModes[6]=3
a.paneWeights[2]=450;a.paneWeights[4]=300;a.scrollbarModes.horizontal='fade';a.hideSingleTab=true;a.autoHideTabs=true;a.pane6ListScrollbarMode='always'
assert.deepEqual(p.decode(p.encode(a)),a)
const normalized=p.normalize(a);normalized.panePlacements['upper-2'].push(4);assert.deepEqual(a.panePlacements['upper-2'],[3])
for(const mutate of [
 v=>v.version=7,
 v=>v.extents['upper-2']=181,
 v=>v.extents['left-inner']=17,
 v=>v.panePlacements['upper-1']=[3],
 v=>v.panePlacements['upper-2']=[],
 v=>v.panePlacements['upper-2']=['3'],
 v=>v.paneVisibility[5]='false',
 v=>v.paneExtents[3]=4097,
 v=>v.paneExtents[3]=0,
 v=>v.paneWeights[3]=251,
 v=>v.paneWeights[2]=0,
 v=>v.paneModes[3]=3,
 v=>v.placements['left-outer']=['help'],
 v=>v.placements['left-outer']=['unknown'],
 v=>delete v.extents['right-inner'],
 v=>v.extents.other=22,
 v=>v.scrollbarModes.horizontal='hidden',
 v=>v.pane6ListScrollbarMode='hidden',
 v=>v.hideSingleTab=1,
 v=>v.artwork={text:'not layout'},
 v=>v.hotkeys={},
 v=>v.strokeByTool={}
]){
 const b=clone(a);mutate(b);assert.equal(p.normalize(b),null);assert.equal(p.encode(b),null)
}
assert.equal(p.decode('{malformed'),null)
assert.equal(p.decode(' '.repeat(p.MAX_TEXT+1)),null)
assert.equal(p.decode('null'),null)
assert.equal(p.decode('[]'),null)
const hidden=clone(defaults);Object.keys(hidden.visibility).forEach(k=>hidden.visibility[k]=false)
assert.deepEqual(p.normalize(hidden),hidden) // recovery button remains independent; do not force a rail visible
console.log('SOUL_LAYOUT_PREFERENCE_POLICY_PASS exact bounded versioned layout, individual pane IDs/order/sizes/modes, no content, hidden rails and malformed refusal')

const legacy=clone(defaults);delete legacy.boundaryLocks
assert.deepEqual(p.normalize(legacy),defaults) // old preferences restore unlocked
const locked=clone(a);locked.boundaryLocks={'rail:left-inner':true,'end:3':true,'split:2:3':true}
assert.deepEqual(p.decode(p.encode(locked)).boundaryLocks,locked.boundaryLocks)
assert.equal(p.splitterBoundaryKey(3,2),'split:2:3')
assert.equal(p.paneEndBoundaryKey(3),'end:3')
assert.equal(p.railBoundaryKey('right-inner'),'rail:right-inner')
for(const value of [{'rail:unknown':true},{'end:9':true},{'split:3:2':true},{'split:2:2':true},{'end:1':false},{'end:1':1},[],null]){
 const invalid=clone(defaults);invalid.boundaryLocks=value;assert.equal(p.normalize(invalid),null)
}
console.log('SOUL_LAYOUT_BOUNDARY_LOCK_POLICY_PASS legacy defaults, stable sparse locks, invalid IDs/order/type refusal')

// Exact known legacy tool may exist anywhere, but never remounts; other
// ordered placements and all unrelated preferences survive unchanged.
for(const rail of Object.keys(a.placements)){
 const old=clone(a);old.placements[rail].splice(1,0,'back')
 assert.deepEqual(p.decode(JSON.stringify(old)),a)
 assert.deepEqual(p.decode(p.encode(old)),a)
 const duplicate=clone(old);duplicate.placements[rail].push('back')
 assert.equal(p.normalize(duplicate),null)
}
console.log('SOUL_LAYOUT_RETIRED_BACK_PASS exact v1 legacy removal only, retained other ordered tools and all preference fields')
for(const rail of Object.keys(a.placements)){
 const old=clone(a);old.placements[rail].splice(1,0,'workspace')
 assert.deepEqual(p.decode(JSON.stringify(old)),a)
 assert.deepEqual(p.decode(p.encode(old)),a)
 const duplicate=clone(old);duplicate.placements[rail].push('workspace')
 assert.equal(p.normalize(duplicate),null)
}
console.log('SOUL_LAYOUT_RETIRED_WK_PASS exact saved legacy WK removed from any rail, existing placements preserved')

const oldDefault=clone(defaults);oldDefault.visibility["upper-2"]=true;oldDefault.placements["upper-2"]=["back"]
assert.deepEqual(p.normalize(oldDefault),defaults)
const custom=clone(oldDefault);custom.placements["upper-2"].push("help");custom.placements["upper-1"]=custom.placements["upper-1"].filter(id=>id!=="help")
const retained=p.normalize(custom);assert.equal(retained.visibility["upper-2"],true);assert.deepEqual(retained.placements["upper-2"],["help"])
const customPane=clone(oldDefault);customPane.panePlacements["left-inner"]=[2,7,8,4];customPane.panePlacements["upper-2"]=[3]
assert.equal(p.normalize(customPane).visibility["upper-2"],true)
const manuallyEnabled=clone(defaults);manuallyEnabled.visibility["upper-2"]=true
assert.deepEqual(p.normalize(manuallyEnabled),manuallyEnabled)
console.log("SOUL_LAYOUT_UPPER_TWO_PASS hide only obsolete default row; preserve custom populated and explicitly enabled empty rows")

const beforeBackground=clone(defaults);delete beforeBackground.workspaceBackground;assert.deepEqual(p.normalize(beforeBackground),defaults)
for(const mode of [{mode:'random'},{mode:'live',observer:'cpu'},{mode:'fixed',observer:'cpu',lat:12.345,lon:-54.321,utc:'2026-12-30T12:34:56'}]){
 const d=clone(defaults);d.workspaceBackground=mode;assert.deepEqual(p.decode(p.encode(d)),d)
}
for(const value of [null,{mode:'live',observer:'cpu',lat:1},{mode:'random',uri:'external'},{mode:'fixed',observer:'cpu',lat:91,lon:0,utc:'2026-12-30T12:34:56'},{mode:'fixed',observer:'cpu',lat:0,lon:0,utc:'2026-02-30T00:00:00'}]){
 const d=clone(defaults);d.workspaceBackground=value;assert.equal(p.normalize(d),null)
}
console.log('SOUL_WORKSPACE_BACKGROUND_POLICY_PASS backward-compatible typed local modes, no live coordinate copy, strict fixed UTC/observer')

const legacyIss=clone(defaults);delete legacyIss.workspaceIssEnabled;assert.deepEqual(p.normalize(legacyIss),defaults)
const tracking=clone(defaults);tracking.workspaceBackground={mode:'live',observer:'cpu'};tracking.workspaceIssEnabled=true;assert.deepEqual(p.decode(p.encode(tracking)),tracking)
assert.equal(p.normalize({...tracking,workspaceIssEnabled:"true"}),null)
console.log("SOUL_WORKSPACE_ISS_POLICY_PASS")

// V1 migration: preserve exact existing pane placements/weights/extents; auto-show only untouched default inner-left.
function asV5(v){const a=clone(v);a.version=5;delete a.snapGrid.perspectiveKind;delete a.snapGrid.curve4;delete a.snapGrid.curve5;delete a.snapGrid.vanish;delete a.snapGrid.perspective3d;for(const rail of Object.keys(a.panePlacements))a.panePlacements[rail]=a.panePlacements[rail].filter(x=>x!==8);for(const field of ["paneVisibility","paneWeights","paneExtents","paneModes"])delete a[field][8];return a;}
function asV1(v){const a=asV5(v);a.version=1;delete a.paneGroups;delete a.snapRail;delete a.snapGrid;for(const rail of Object.keys(a.panePlacements))a.panePlacements[rail]=a.panePlacements[rail].filter(x=>x!==7);for(const field of ["paneVisibility","paneWeights","paneExtents","paneModes"])delete a[field][7];return a;}
assert.deepEqual(p.normalize(asV1(defaults)),defaults);assert.deepEqual(p.normalize(asV1(a)),a);
const prior=asV1(defaults);prior.paneExtents[3]=150;prior.paneWeights[2]=450;prior.paneWeights[3]=300;const migrated=p.normalize(prior);assert.equal(migrated.paneVisibility[7],false);assert.equal(migrated.paneExtents[3],150);assert.equal(migrated.paneWeights[2],450);assert.deepEqual(migrated.panePlacements["left-inner"],[2,3,7,8,4]);assert.equal(migrated.paneVisibility[8],false);
assert.equal(p.normalize({...prior,boundaryLocks:{"end:7":true}}),null);assert.equal(p.paneEndBoundaryKey(7),"end:7");assert.equal(p.splitterBoundaryKey(7,4),"split:4:7");
assert.deepEqual(p.decode(p.encode(migrated)),migrated);
console.log("SOUL_PANE7_MIGRATION_PASS legacy defaults, custom preserved hidden and exact current roundtrip");

const v2=asV5(defaults);v2.version=2;delete v2.paneGroups;delete v2.snapRail;delete v2.snapGrid;assert.deepEqual(p.normalize(v2),defaults);
const stacked=clone(defaults);stacked.paneGroups=[{members:[3,7],active:7}];assert.deepEqual(p.decode(p.encode(stacked)),stacked);
for(const groups of [[{members:[3,7],active:5}],[{members:[3,4],active:3}],[{members:[3,7,5],active:3}],[{members:[3,7],active:7},{members:[7,4],active:4}],[{members:[3,3],active:3}],[{members:[3],active:3}],[{members:[3,7],active:7,extra:1}],null]){const z=clone(stacked);z.paneGroups=groups;assert.equal(p.normalize(z),null);}
console.log("SOUL_PANE_GROUP_POLICY_PASS exact contiguous same-rail member identities, active member, v1/v2 migration, malformed refusal");

const v3=asV5(defaults);v3.version=3;delete v3.snapRail;delete v3.snapGrid;v3.visibility["upper-2"]=false;assert.deepEqual(p.normalize(v3),defaults);
const customHidden=clone(v3);customHidden.extents["upper-2"]=40;assert.equal(p.normalize(customHidden).visibility["upper-2"],false);const savedHidden=clone(defaults);savedHidden.visibility["upper-2"]=false;assert.deepEqual(p.normalize(savedHidden),savedHidden);
const snapping=clone(defaults);snapping.snapRail.history=75;snapping.snapGrid.mode=2;snapping.snapGrid.parallel={angle:45,spacing:22};assert.deepEqual(p.decode(p.encode(snapping)),snapping);
for(const mutate of [v=>v.snapGrid.mode=12,v=>v.snapGrid.parallel.angle=180,v=>v.snapGrid.hash.x=-1000001,v=>v.snapGrid.radial.step=0,v=>v.snapRail.history=5,v=>v.snapGrid.fake=true]){const t=clone(snapping);mutate(t);assert.equal(p.normalize(t),null);}
console.log("SOUL_SNAP_LAYOUT_POLICY_PASS one-time old default rail enable, explicit hidden preserved, exact typed dividers/grid config");

const old4=asV5(defaults);old4.version=4;delete old4.snapGrid.circle;delete old4.snapGrid.arc;delete old4.snapGrid.perspective;delete old4.snapGrid.room;old4.snapGrid.mode=4;const migrated4=p.normalize(old4);assert.equal(migrated4.version,6);assert.equal(migrated4.snapGrid.mode,4);assert.deepEqual(migrated4.snapGrid.radial,old4.snapGrid.radial);
for(const mode of [5,6,7,8,9]){const t=clone(defaults);t.snapGrid.mode=mode;assert.deepEqual(p.decode(p.encode(t)),t);}
for(const points of [[[0,0],[.5,.5],[1,1]],[[0,0],[0,0],[1,1]]]){const t=clone(defaults);t.snapGrid.arc={points};assert.equal(p.normalize(t),null);}

const prior5=asV5(defaults);assert.deepEqual(p.normalize(prior5),defaults);
const custom5=asV5(a);custom5.paneGroups=[{members:[7,4],active:4}];custom5.boundaryLocks={"end:7":true,"split:4:7":true};
const migration5=p.normalize(custom5);assert.deepEqual(migration5.panePlacements["left-inner"],[7,4,8,2]);assert.deepEqual(migration5.paneGroups,custom5.paneGroups);assert.equal(migration5.paneVisibility[8],false);assert.deepEqual(migration5.boundaryLocks,custom5.boundaryLocks);assert.deepEqual(migration5.snapGrid,Object.assign(p.defaultSnapGrid(),custom5.snapGrid));
assert.equal(p.normalize({...prior5,boundaryLocks:{"end:8":true}}),null);
const pane8=clone(defaults);pane8.paneGroups=[{members:[7,8],active:8}];pane8.boundaryLocks={"end:8":true,"split:7:8":true};pane8.paneExtents[8]=76;assert.deepEqual(p.decode(p.encode(pane8)),pane8);
console.log("SOUL_PANE8_MIGRATION_PASS exact untouched v5 default, existing customized group preserved, new independent pane extent, lock and cold roundtrip");
for(const rail of Object.keys(a.placements)){
 const old=clone(a);old.placements[rail].splice(1,0,'show-all');assert.deepEqual(p.decode(JSON.stringify(old)),a);
 const duplicate=clone(old);duplicate.placements[rail].push('show-all');assert.equal(p.normalize(duplicate),null);
}
console.log("SOUL_LAYOUT_RETIRED_SHOW_RAILS_PASS");

const railBeforeSoft=clone(snapping);delete railBeforeSoft.snapRail.aa;delete railBeforeSoft.snapRail.stabilizer;
const railMigrated=p.normalize(railBeforeSoft);assert.deepEqual(railMigrated.snapRail,snapping.snapRail);
for(const v of [{...snapping.snapRail,aa:59},{...snapping.snapRail,stabilizer:261},{history:56,bank:210,dropdown:96,aa:123}]){
 const bad=clone(snapping);bad.snapRail=v;assert.equal(p.normalize(bad),null);
}
console.log("SOUL_SNAP_RAIL_NEW_DIVIDERS_PASS");

const oldRoom=clone(snapping);oldRoom.snapGrid.mode=8;oldRoom.snapGrid.perspective={points:[[.13,.29],[.89,.31],[.5,.8]]};delete oldRoom.snapGrid.room;delete oldRoom.snapGrid.perspectiveKind;delete oldRoom.snapGrid.curve4;delete oldRoom.snapGrid.curve5;delete oldRoom.snapGrid.vanish;delete oldRoom.snapGrid.perspective3d;
const roomMigration=p.normalize(oldRoom);assert.equal(roomMigration.snapGrid.mode,8);assert.deepEqual(roomMigration.snapGrid.perspective,oldRoom.snapGrid.perspective);assert.deepEqual(roomMigration.snapGrid.room,p.defaultSnapGrid().room);
const malformedRoom=clone(defaults);malformedRoom.snapGrid.room={x:1000001,y:.35};assert.equal(p.normalize(malformedRoom),null);
oldRoom.snapGrid.mode=9;assert.equal(p.normalize(oldRoom),null);
const invalid4=clone(old4);invalid4.snapGrid.mode=9;assert.equal(p.normalize(invalid4),null);
console.log("SOUL_ROOM_STABLE_PERSPECTIVE_MIGRATION_PASS");
const manySnap=clone(defaults);manySnap.snapGrid.mode=8;
manySnap.snapGrid.perspective.points=Array.from({length:p.MAX_PERSPECTIVE_POINTS},(_,i)=>[(i%16+1)/17,(Math.floor(i/16)+1)/17].map(v=>Math.round(v*100000)/100000));
assert.deepEqual(p.decode(p.encode(manySnap)),manySnap);
const oneSnap=clone(defaults);oneSnap.snapGrid.perspective.points=[[.5,.5]];assert.deepEqual(p.decode(p.encode(oneSnap)),oneSnap);
const tooManySnap=clone(manySnap);tooManySnap.snapGrid.perspective.points.push([0,0]);assert.equal(p.encode(tooManySnap),null);
console.log("SOUL_SNAP_UNLIMITED_POINT_LAYOUT_PASS");
const offpageSnap=clone(defaults);
offpageSnap.snapGrid.hash.x=-.25;offpageSnap.snapGrid.radial.y=1.25;offpageSnap.snapGrid.room.y=-.25;
offpageSnap.snapGrid.circle.points=[[-.3,.5],[.4,.5]];
offpageSnap.snapGrid.arc.points=[[-.5,.6],[.5,.2],[1.5,.6]];
offpageSnap.snapGrid.perspective.points=[[-.5,.5],[1.5,.5],[.5,-.5],[.5,1.5]];
assert.deepEqual(p.decode(p.encode(offpageSnap)),offpageSnap);
console.log("SOUL_SNAP_OFFPAGE_PERSISTENCE_PASS");
const previousStraight=clone(offpageSnap);
for(const key of ["perspectiveKind","curve4","curve5","vanish","perspective3d"])delete previousStraight.snapGrid[key];
const migratedStraight=p.decode(JSON.stringify(previousStraight));
assert.deepEqual(migratedStraight.snapGrid.perspective,offpageSnap.snapGrid.perspective);
assert.equal(migratedStraight.snapGrid.perspectiveKind,"straight");
const curves=clone(defaults);curves.snapGrid.mode=8;curves.snapGrid.perspectiveKind="five";
curves.snapGrid.curve4.points=[[-.2,.4],[1.2,.4],[.4,-.2],[.4,1.2]];
curves.snapGrid.curve5.points=[[-.4,.6],[1.4,.6],[.6,-.4],[.6,1.4],[.6,.6]];
assert.deepEqual(p.decode(p.encode(curves)),curves);
const badCurves=clone(curves);badCurves.snapGrid.curve4.points=[[0,0],[1,0],[0,.2],[1,.2]];
assert.equal(p.normalize(badCurves),null);
console.log("SOUL_SNAP_CURVED_VARIANTS_PERSISTENCE_PASS");

const preVanish=clone(defaults);delete preVanish.snapGrid.vanish;delete preVanish.snapGrid.perspective3d;preVanish.snapGrid.mode=3;preVanish.snapGrid.hash={x:.1,y:.7,spacing:44};
const migratedVanish=p.normalize(preVanish);assert.equal(migratedVanish.snapGrid.mode,3);assert.deepEqual(migratedVanish.snapGrid.hash,preVanish.snapGrid.hash);assert.deepEqual(migratedVanish.snapGrid.vanish,defaults.snapGrid.vanish);
preVanish.snapGrid.mode=6;assert.equal(p.normalize(preVanish),null);
const vanishing=clone(defaults);vanishing.snapGrid.mode=6;vanishing.snapGrid.vanish={points:[[-.2,.8],[.4,0],[1.2,.8],[.6,0]]};assert.deepEqual(p.decode(p.encode(vanishing)),vanishing);
for(const points of [[[0,0],[1,1],[0,1],[1,2]],[[0,0],[1,1],[1,1],[0,0]],[[0,0],[1,1],[0,1],[1,2.000000001]]]){const t=clone(vanishing);t.snapGrid.vanish={points};assert.deepEqual(p.decode(p.encode(t)),t);}
const badVanish=clone(vanishing);badVanish.snapGrid.vanish={points:[[0,0],[0,0],[0,1],[1,1]]};assert.equal(p.normalize(badVanish),null);
console.log("SOUL_VANISHING_GRID_POLICY_PASS");

const prior3d=clone(defaults);delete prior3d.snapGrid.perspective3d;prior3d.snapGrid.mode=6;const migration3d=p.normalize(prior3d);assert.deepEqual(migration3d.snapGrid.vanish,prior3d.snapGrid.vanish);assert.deepEqual(migration3d.snapGrid.perspective3d,p.defaultPerspective3d());
const rigs=clone(defaults);rigs.snapGrid.mode=10;rigs.snapGrid.perspective3d={activeId:2,nextId:3,rigs:[p.defaultPerspectiveRig(),{...p.defaultPerspectiveRig(2),yaw:-20,pitch:18,roll:60,fov:72,x:-.1,y:1.1,yz:true}]};assert.deepEqual(p.decode(p.encode(rigs)),rigs);
const panned=clone(rigs);Object.assign(panned.snapGrid.perspective3d.rigs[1],{panRight:.75,panUp:-.5});assert.deepEqual(p.decode(p.encode(panned)),panned);
for(const change of [r=>delete r.panUp,r=>r.panRight=17,r=>r.panUp="0"]){const t=clone(panned);change(t.snapGrid.perspective3d.rigs[1]);assert.equal(p.normalize(t),null);}
for(const mutate of [v=>v.snapGrid.perspective3d.activeId=9,v=>v.snapGrid.perspective3d.rigs[1].yaw=181,v=>Object.assign(v.snapGrid.perspective3d.rigs[1],{xy:false,xz:false,yz:false}),v=>v.snapGrid.perspective3d.rigs[1].id=1]){const t=clone(rigs);mutate(t);assert.equal(p.normalize(t),null);}
console.log("SOUL_3D_PERSPECTIVE_POLICY_PASS");
const classic=clone(rigs);classic.snapGrid.mode=11;assert.deepEqual(p.decode(p.encode(classic)),classic);

const oldTools=clone(a);delete oldTools.toolRows;assert.deepEqual(p.normalize(oldTools).toolRows,p.defaultToolRows())
const moved=clone(a);moved.toolRows=p.moveTool(moved.toolRows,"1:0",2,2);assert.equal(moved.toolRows[2][2],"1:0");assert.deepEqual(p.decode(p.encode(moved)),moved)
assert.equal(p.moveTool(moved.toolRows,"fake",0,0),null)
assert.equal(p.moveTool(moved.toolRows,"1:0",3,0),null)
for(const v of [[[ "1:0" ],[],[]], [[],[],[]], [["fake"],[],[]]]){const bad=clone(a);bad.toolRows=v;assert.equal(p.normalize(bad),null)}
const duplicate=clone(a);duplicate.toolRows[0][1]=duplicate.toolRows[0][0];assert.equal(p.normalize(duplicate),null)

// Future inventory extension preserves the authored old order/locations.
const future=p.defaultToolRows();future[1].splice(2,0,"future-tool");
const upgraded=p.migrateToolRows(moved.toolRows,future,[p.defaultToolRows()]);
assert(upgraded[1].includes("future-tool"));assert.deepEqual(upgraded.map(row=>row.filter(id=>id!=="future-tool")),moved.toolRows)
assert.equal(p.migrateToolRows([[],[],[]],future,[p.defaultToolRows()]),null)
