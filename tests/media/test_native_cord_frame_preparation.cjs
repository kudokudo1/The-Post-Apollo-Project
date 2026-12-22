const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const source=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
const load=(name,globals={})=>vm.createContext(globals);
function library(name,globals={}) {
    const ctx=load(name,globals);
    vm.runInContext(source(name).replace(/^\.(?:pragma|import).*$/gm,""),ctx);
    return ctx;
}
const geometry=library("MediaDeckCordGeometry.js");
const frame=library("MediaDeckCordNativeFrame.js",{Cord:geometry});
const inventory=library("ApolloSongCordInventory.js");
const output={name:"DP-1",x:0,y:0,width:900,height:700};
const p={serial:42,output:"DP-1",from:{x:100,y:90,width:180,height:100},to:{x:158,y:123,width:180,height:100}};
const job=frame.request(output,p);
const a={front:{x:125,y:110},junction:{x:143,y:110},angle: -90,axis:{x:1,y:0},scale:.7,seated:true};
const b={front:{x:612,y:350},junction:{x:598,y:350},angle:90,axis:{x:-1,y:0},scale:.7,seated:true};
let out=frame.compose(job,a,b,true,750,0);
assert.equal(out.serial,42);
assert.equal(out.first.front.x,183);
assert.equal(out.first.front.y,143);
assert.equal(out.second.front.x,612);
assert.equal(geometry.routeEndpoint(out.route,false).x,out.first.junction.x);
assert.equal(geometry.routeEndpoint(out.route,true).y,out.second.junction.y);
for (const coord of [(j)=>({output:"DP-2"}),(j)=>({to:{...j.to,width:181}}),(j)=>({to:{...j.to,x:850}}),()=>({serial:0})])
    assert.equal(frame.request(output,{...p,...coord(p)}),null);
assert.equal(frame.compose(job,a,b,true,50,0),null);
out=frame.compose(job,a,b,false,820,0);
assert.equal(out.first.front.x,125);
assert.equal(out.second.front.x,670);
assert.equal(geometry.routeEndpoint(out.route,true).x,out.second.junction.x);
assert.equal(a.front.x,125);
const one={sourceScreen:output,layoutConnector:"ethernet",ownsOpticalSocketForPaint:()=>true,
    prepareOpticalEthernetFrame:()=>out};
inventory.register(one);
assert.equal(inventory.prepareOpticalEthernetFrame(output,p),out);
assert.equal(inventory.prepareOpticalEthernetFrame({...output},p),null);
const extra={...one,layoutConnector:"hdmi"};
inventory.register(extra);
assert.equal(inventory.prepareOpticalEthernetFrame(output,p),null);
inventory.unregister(extra);
assert.equal(inventory.prepareOpticalEthernetFrame(output,p),out);
inventory.unregister(one);
assert.equal(inventory.prepareOpticalEthernetFrame(output,p),null);
console.log("PASS compositor proposal prep: exact two joints, mate stationary, ambiguous/out-of-bounds/overreach refusal, no live writes");
// Invoke the exact ApolloSong entry-point bodies against disposable observed
// state. This does not run a native Wayland move or authenticate a resource.
const app=source("MediaDeckApolloSongCord.qml");
const method=name=>app.match(new RegExp("function "+name+"\\([^]+?\\n    \\}"))[0];
const ends=[
    {headId:"wire:a",socketKey:"optical:ethernet",hasClaim:true,fitted:{},paintHead:true,livePaintHeadFrame:a},
    {headId:"wire:b",socketKey:"cpu-plus:ethernet",hasClaim:true,fitted:{},paintHead:true,livePaintHeadFrame:b}
];
const owner={body:{output:"DP-1",x:102,y:98},leftBand:2,faceTop:8,implicitWidth:180,implicitHeight:100,
    hasExactOriginOn: screen=>screen===output};
ends[0].nativeSeat={host:{nativeFrameOwner:owner}};
const state={NativeFrame:frame,sourceScreen:output,layoutConnector:"ethernet",cordsVisible:true,
    captured:null,desktopParked:false,layoutMotionActive:()=>false,portPolicy:{busy:()=>false},
    a:ends[0],b:ends[1],shownLeadLength:750,freeSlackSide:0,cordId:"wire",firstId:"wire:a",secondId:"wire:b"};
const prepare=vm.runInNewContext("("+method("prepareOpticalEthernetFrame")+")",state);
const prepared=prepare(p);
assert.equal(prepared.firstSocket,"optical:ethernet");
assert.equal(prepared.secondSocket,"cpu-plus:ethernet");
assert.equal(prepared.cordId,"wire");
assert.equal(prepare({...p,from:{...p.from,x:99}}),null);
ends[1].nativeSeat={host:{nativeFrameOwner:{}}};
assert.equal(prepare(p),null);
ends[1].nativeSeat=null;
ends[1].hasClaim=false;
assert.equal(prepare(p),null);
assert.equal(ends[0].socketKey,"optical:ethernet");
console.log("PASS exact ApolloSong pilot entry refuses stale body, native mate and disconnected mate");
