const assert=require("node:assert/strict");
const fs=require("node:fs");
const {resolve}=require("node:path");
const vm=require("node:vm");
const read = f=>fs.readFileSync(resolve(__dirname,"../..",f),"utf8");
const deck=read("widgets/MediaDeckW.qml");
const transport=read("widgets/MediaDeckRecorderTransport.qml");
const lifted=read("widgets/MediaDeckEjectedTakeDisc.qml");
const video=read("widgets/MediaDeckVideoScreen.qml");
function fn(s,a,b) {
    const i=s.indexOf(a);const j=s.indexOf(b,i);
    assert.ok(i>=0&&j>i,[a,b]);
    return s.slice(i,j);
}
const wav=Object.freeze({kind:"take",ref:"file:///a.wav",identity:"wav1",diameter:100});
const dvd=Object.freeze({identity:"dvd1"}), source={}, screen={};
const player={position:2400,duration:12000};
const tinyVideo={media:dvd,scrubTicket:"dvd-ticket"};
const exact={receipt:dvd,output:screen};
const DiscWheel=vm.runInNewContext(read("widgets/MediaDeckLooseDiscWheel.js").replace(".pragma library","").replace(/^\.import.*$/m,"")
    +"\n({delta,mountedAngle,turnMounted})");
const c={physicalTop:wav,faceOpen:true,replayPaused:true,playing:false,openedWaveIdentity:wav.identity,
    playbackTake:wav.ref,physicalWav:wav.ref,canSeekKey:true,take:wav.ref,player,scrubTicket:"dvd-ticket",
    opticalLiftSurface:source,screen,opticalMountedReceipt:dvd,tinyVideo,opticalEjectStage:null,
    opticalDiscPickup:{landing:false},px7TopHover:null,px7TopLanding:null,px7TapeRackView:false,DiscWheel,mountedDiscWheelRevision:0,
    opticalSpindle:{scrubTicket:"dvd-ticket",scrubDuration:12000,scrubPosition:4000}};
vm.runInNewContext(fn(deck,"    function mountedHandAngle(","    readonly property alias opticalSpindleSeat:")
    +fn(transport,"    function seekByKey(","    function skipTarget(")
    +fn(deck,"    function mountedWheelStep(","    function opticalMountedScrubCutout(")
    +fn(video,"    function seekOwnedDvd(","    readonly property bool starting:"),c);
tinyVideo.seekOwnedDvd=c.seekOwnedDvd;
const wheel={pixelDelta:{y:0},angleDelta:{y:120},x:60,y:60};
assert.equal(c.mountedWheelStep(wheel),2500);
assert.equal(c.mountedWheelStep({pixelDelta:{y:-1000},angleDelta:{y:120}}),-7500);
assert.equal(c.seekMountedTakeByWheel(wav,2500),true);
assert.equal(player.position,4900);assert.equal(c.replayPaused,true);
assert.equal(c.seekMountedTakeByWheel({...wav},2500),false);
assert.equal(c.seekMountedTakeByWheel(wav,NaN),false);
c.openedWaveIdentity="replacement";
assert.equal(c.seekMountedTakeByWheel(wav,900),false);
c.openedWaveIdentity=wav.identity;
c.replayPaused=false;
assert.equal(c.seekMountedTakeByWheel(wav,900),false);
c.replayPaused=true;
assert.equal(c.wheelMountedDvd(source,exact,wheel),true);
assert.equal(player.position,6500);
assert.equal(c.wheelMountedDvd({},exact,wheel),false);
assert.equal(c.wheelMountedDvd(source,{receipt:{...dvd},output:screen},wheel),false);
c.opticalEjectStage={};
assert.equal(c.wheelMountedDvd(source,exact,wheel),false);
c.opticalEjectStage=null;
assert.equal(DiscWheel.mountedAngle(dvd),20);
c.opticalSpindle.scrubTicket="superseded";
assert.equal(c.wheelMountedDvd(source,exact,wheel),true);
assert.equal(player.position,6500); // a stale seek still refuses; the actual face may turn
assert.equal(DiscWheel.mountedAngle(dvd),40);
assert.equal(c.wheelMountedDvd(source,exact,{...wheel,buttons:1}),false);
assert.equal(DiscWheel.mountedAngle(dvd),40);
const blank=Object.freeze({kind:"mini-cdr",diameter:100});
let seeks=0;
const menu={get frontMedia(){return {mode:c.px7TopSeat?"seated":"front",receipt:c.px7TopSeat??this.visibleTopReceipt}},glassSettled:true,lidRaised:false,takePort:{seekMountedTakeByWheel:()=>{seeks++;return true;}}};
c.px7TopMenu=menu;c.px7TopSeat=wav;
assert.equal(c.wheelSeatedPx7(menu,wav,wheel),true);
assert.equal(DiscWheel.mountedAngle(wav),20);assert.equal(seeks,1);
assert.equal(c.wheelSeatedPx7(menu,{...wav},wheel),false);
c.px7TopSeat=blank;
assert.equal(c.wheelSeatedPx7(menu,blank,wheel),true);
assert.equal(DiscWheel.mountedAngle(blank),20);assert.equal(seeks,1);
menu.lidRaised=true;c.px7TopSeat=wav;
assert.equal(c.wheelSeatedPx7(menu,wav,wheel),true);assert.equal(seeks,1);
const top={mounted:{receipt:wav}};
c.px7TopReady=true;c.px7TopLiftSurface=top;
assert.equal(c.wheelMountedPx7(top,{receipt:wav},wheel),false);
assert.equal(c.wheelMountedPx7(top,top.mounted,wheel),true);
const dome=fn(deck,"                    id: domeTrackball","                // Keep the same short-middle gesture");
const handler=fn(dome,"                    onWheel: wheel => {","\n                }")
    .replace(/^\s*onWheel:/,"");
let rolls=0, turns=0;
const scope={width:120,Qt:{point:(x,y)=>({x,y})},deck:{px7TopSeat:wav,wheelSeatedPx7:()=>{turns++;return true;}},
    takeMenu:{frontMediaHit:point=>point.x<110 && scope.deck.px7TopSeat ? {mode:"seated",receipt:scope.deck.px7TopSeat} : null,discCenterY:60,lidRaised:false,glassSettled:true,wheelSurface:()=>rolls++,
        takePort:{}}};
const gesture=vm.runInNewContext(handler,scope);
gesture(wheel);assert.deepEqual([turns,rolls,wheel.accepted],[1,0,true]);
gesture({...wheel,x:118});assert.deepEqual([turns,rolls],[1,1]);
scope.deck.px7TopSeat=null; gesture(wheel); assert.deepEqual([turns,rolls],[1,2]);
scope.deck.px7TopSeat={kind:"mini-cdr",diameter:100};gesture(wheel);assert.deepEqual([turns,rolls],[2,2]);
assert.match(lifted,/layer\.mountedWheel\(exact,event\) === true/);
assert.match(deck,/mountedWheel: opticalLiftOwner \?/);
console.log("Exact upper disc rotation, existing DVD/WAV seek, blank passive turn and browse fall-through passed");
