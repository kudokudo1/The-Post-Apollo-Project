const assert=require("node:assert/strict");
const vm=require("node:vm");
const text=require("node:fs").readFileSync(require("node:path").resolve(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
function method(name) {
    const start=text.indexOf("    function "+name+"(");
    assert(start>=0,name);
    const a=text.indexOf("{",start); let depth=0;
    for(let i=a;i<text.length;i++){
        if(text[i]==="{")depth++;
        if(text[i]==="}"&&--depth===0)return text.slice(start,i+1);
    }
    throw Error(name);
}
const stackText=require("node:fs").readFileSync(require("node:path").resolve(__dirname,"../../components/Px7DiscStack.js"),"utf8").replace(/^\.pragma library/m,"");
const Px7DiscStack=vm.runInNewContext(stackText+"\n({lowerMouthDiscKind});");
const cd={kind:"take",identity:"real"}, calls=[];
const menu={visible:true,glassSettled:true,slide:1,canBrowse:true,frontEntry:"track",
    visibleTopReceipt:cd,tapeReelBusy:()=>false,canSetOutCartridge:()=>false,
    ejectSeatedExact:r=>(calls.push(["seated",r]),true),
    ejectFront:(entry,r)=>(calls.push(["front",entry,r]),true),
    setOutCartridge:entry=>(calls.push(["cartridge-stock",entry]),true)};
const c={Px7DiscStack,px7MagazineStage:null,px7MagazineAdmission:null,px7MagazineTapes:[],
    px7Magazine:[],px7CassetteAtMouth:null,px7MagazineSelection:null,px7MagazineUnoccupiedMotion:true,
    px7Cassette:{x:0,y:200,width:100,height:80,awaitingFeed:false,sourceBounds:{width:100},bayFitScale:1,looseGap:10,seatDepth:80,place(depth,stage){this.depth=depth;this.stage=stage;}},
    px7LooseTape:{token:null,park(tape,destination,anchor){calls.push(["cassette",tape,destination,anchor]);this.token=tape;return true;}},
    sideRecorderCapture:{phase:"idle",busy:false,typedCaptureActive:false},
    px7MiniDisc:{hasCart:false,loaded:null,output:null,busy:false,
        canEjectLoaded(r){return !!r && r===this.loaded && !this.busy;},
        eject(r){if(!this.canEjectLoaded(r))return false;calls.push(["mounted-cartridge",r]);return true;}},menuOpen:true,rightSidePanelOpen:true,recorderControlsReady:true,recorderTakeBrowserOpen:true,
    px7TapeRackView:false,px7TopMenu:menu,recorderInputPickerOpen:false,recorderOutputPickerOpen:false,
    px7TopHover:false,px7TopLanding:false,px7TopIdle:()=>true,px7TopFits:r=>r.identity!=="invalid",px7TopSeat:null,
    screen:{width:500,height:400},rightSidePanelWidth:200,recorderTapeLeft:10,PhysicalCassette:{valid:t=>!!t},
    Qt:{point:(x,y)=>({x,y})},px7TapeScreenPoint:p=>({x:p.x+30,y:p.y+200})};
vm.runInNewContext(["canEjectPx7MagazineCassette","px7PhysicalEjectTicket","executePx7PhysicalEject","px7CassetteDeparture","ejectPx7MagazineCassette"].map(method).join("\n"),c);
const click=()=>c.executePx7PhysicalEject(c.px7PhysicalEjectTicket());
assert.equal(click(),true); assert.deepEqual(calls.pop(),["front","track",cd]);
const blank={kind:"mini-cdr",identity:"stock:mini-cdr"};
menu.visibleTopReceipt=blank; menu.frontEntry="stock:mini-cdr";
assert.equal(click(),true); assert.deepEqual(calls.pop(),["front","stock:mini-cdr",blank]);
c.px7TopSeat=cd;
assert.equal(click(),true); assert.deepEqual(calls.pop(),["seated",cd]);
for(const kind of ["px7-mp3-example","px7-flac-example","px7-ogg-example","px7-ogg-vorbis"]) {
    const exact=Object.freeze({kind,identity:"invalid"});
    c.px7TopSeat=null; menu.frontEntry="example"; menu.visibleTopReceipt=exact;
    assert.equal(click(),false,"unadmitted browse receipt refused");
    c.px7TopSeat=exact;
    assert.equal(click(),false,"invalid exact proof remains refused");
    const valid=Object.freeze({kind,identity:"valid"});
    c.px7TopSeat=valid;
    assert.equal(click(),true,"exact valid ordinary receipt shares physical eject control");
    assert.deepEqual(calls.pop(),["seated",valid]);
}
c.px7TopSeat={kind:"voice-o-graph",identity:"voice"};
assert.equal(click(),false,"Voice-O-Graph never uses ordinary physical eject key");
c.px7TopSeat=cd;menu.visibleTopReceipt=blank;menu.frontEntry="stock:mini-cdr";
const held=c.px7PhysicalEjectTicket(); c.px7TopSeat={...cd};
assert.equal(c.executePx7PhysicalEject(held),false);
c.px7TopSeat=null;menu.frontCartridge={kind:"cartridge"};menu.frontEntry="stock-cartridge";
menu.canSetOutCartridge=x=>x===menu.frontCartridge;
assert.equal(click(),true);assert.deepEqual(calls.pop(),["cartridge-stock","stock-cartridge"]);
menu.canSetOutCartridge=()=>false;
// One physical mouth, same exact current cartridge owner, no live browsing
// requirement. A busy cartridge never falls through to another disc.
const md=Object.freeze({kind:"blank-minidisc",name:"Blank MiniDisc"});
const dp=Object.freeze({kind:"blank-dataplay",name:"Blank DataPlay"});
c.px7MiniDisc.hasCart=true;c.px7MiniDisc.loaded=md;c.px7MiniDisc.output=c.screen;
c.recorderTakeBrowserOpen=false;
assert.equal(click(),true);assert.deepEqual(calls.pop(),["mounted-cartridge",md]);
const heldCartridge=c.px7PhysicalEjectTicket();
c.px7MiniDisc.loaded=dp;
assert.equal(c.executePx7PhysicalEject(heldCartridge),false,"stale receipt cannot eject replacement");
assert.equal(click(),true);assert.deepEqual(calls.pop(),["mounted-cartridge",dp]);
c.px7MiniDisc.busy=true;
assert.equal(click(),false,"active capture/verification cannot fall through to globe");
c.px7MiniDisc.busy=false;
const heldOutput=c.px7PhysicalEjectTicket();c.px7MiniDisc.output={...c.screen};
assert.equal(c.executePx7PhysicalEject(heldOutput),false);
c.px7MiniDisc.hasCart=false;c.px7MiniDisc.loaded=null;c.recorderTakeBrowserOpen=true;

for (const set of [
    v=>c.px7MagazineStage=v?{}:null, v=>c.px7MagazineAdmission=v?{}:null,
    v=>c.px7Cassette.awaitingFeed=v,v=>c.px7MiniDisc.hasCart=v,v=>c.px7TapeRackView=v,
    v=>c.px7TopHover=v,v=>c.px7TopLanding=v,v=>c.recorderInputPickerOpen=v,
    v=>menu.lidRaised=v,v=>menu.closeStackPending=v,v=>menu.glassSettled=!v,
    v=>menu.slide=v?.5:1,v=>c.px7TopIdle=()=>!v
]) {
    set(true); assert.equal(click(),false); set(false);
}
const mouth={label:"Inserted",id:"front",width:70,height:50};
const other={label:"Browsing",id:"archive",width:75,height:55};
c.px7Magazine=[other];c.px7MagazineTapes=[mouth,other];c.px7CassetteAtMouth=mouth;c.px7MagazineSelection=other;
c.px7Cassette.physicalTape=mouth;
assert.equal(c.px7PhysicalEjectTicket().receipt,mouth,"physical Eject uses the inserted tape, not selected archive");
for (const phase of ["starting","recording","paused","stopping","cancelling"]) {
    c.sideRecorderCapture.phase=phase;
    assert.equal(click(),false,"must finish capture first: "+phase);
    assert.equal(calls.length,0);
}
c.sideRecorderCapture.phase="idle";
for(const field of ["busy","typedCaptureActive"]) {
    c.sideRecorderCapture[field]=true;assert.equal(click(),false);c.sideRecorderCapture[field]=false;
}
c.px7LooseTape.token={id:"already-loose"}; assert.equal(click(),false,"do not replace loose or eject a disc");
c.px7LooseTape.token=null;
const pressed=c.px7PhysicalEjectTicket();
const originalScreen=c.screen;c.screen={...originalScreen};
assert.equal(c.executePx7PhysicalEject(pressed),false,"changed output while held");
c.screen=originalScreen;
c.px7CassetteAtMouth=null;c.px7MagazineSelection=mouth;
assert.equal(c.executePx7PhysicalEject(pressed),false,"same object moved to magazine during press");
c.px7CassetteAtMouth=mouth;c.px7MagazineSelection=other;
// No space below the mouth: the exact receipt remains ejectable, not
// replaced, and both ends of its animation stay on the same output.
const normal=c.px7CassetteDeparture(mouth);
assert.equal(normal.anchor.y,200);
assert.equal(normal.destination.y,220);
c.px7TapeScreenPoint=p=>({x:p.x+30,y:p.y+390});
let cramped=c.px7CassetteDeparture(mouth);
assert.equal(cramped.anchor.y,350);assert.equal(cramped.destination.y,350);
assert.equal(cramped.destination.x,230,"outside right side instead of under clipped mouth");
assert.equal(c.px7PhysicalEjectTicket().receipt,mouth);
c.screen.width=120;
cramped=c.px7CassetteDeparture(mouth);
assert.ok(cramped.destination.x>=0&&cramped.destination.x+mouth.width<=c.screen.width);
c.screen.height=40;assert.equal(c.px7CassetteDeparture(mouth),null);assert.equal(click(),false);
c.screen.height=400;c.px7Cassette.bayFitScale=.2;
assert.ok(c.px7CassetteDeparture(mouth),"receipt still releases after resizing the mouth smaller");
c.px7Cassette.bayFitScale=1;
c.screen.height=400;c.screen.width=500;
const park=c.px7LooseTape.park;
c.px7LooseTape.park=()=>false;
assert.equal(click(),false);assert.equal(c.px7Cassette.physicalTape,mouth);assert.equal(c.px7Magazine[0],other);
c.px7LooseTape.park=park;
assert.equal(click(),true);assert.equal(calls.at(-1)[1],mouth);assert.equal(calls.at(-1)[2].y,350);
assert.equal(c.px7LooseTape.token,mouth); assert.equal(c.px7Magazine.length,1); assert.equal(c.px7Magazine[0],other);
assert.equal(c.px7Cassette.transferred,true);assert.equal(c.px7Cassette.physicalTape,mouth);
calls.length=0;
c.px7LooseTape.token=null;c.px7CassetteAtMouth=null;c.px7MagazineTapes=[other];c.px7MagazineSelection=other;
assert.equal(click(),true);assert.equal(calls.at(-1)[1],other,"empty mouth retains existing magazine-selected eject");
calls.length=0;
c.px7MagazineTapes=[];c.px7MagazineSelection=null;c.px7LooseTape.token=null;
c.px7TopSeat={kind:"voice-o-graph",identity:"voice"};assert.equal(click(),false);
c.px7TopSeat={kind:"take",identity:"invalid"};assert.equal(click(),false);assert.equal(calls.length,0);
assert.match(text.slice(text.indexOf("id: cassetteEjectKey"),text.indexOf("id: takeSkipSeat")),/onLeftClicked:[\s\S]*?executePx7PhysicalEject\(exact\)/);
console.log("PX-7 actual cassette precedence, exact pressed receipt, busy capture refusal, media retention and disc/stock dispatch PASS");

// The physical mouth itself must not use the browsing selection or make
// a partial pop when its exact current receipt cannot depart.
const route={px7MouthActionReceipt:mouth,px7CassetteAtMouth:mouth,px7MagazineStage:null,
  recorderFullTapeRoom:false,px7MouthCanFeed:true,Qt:{MiddleButton:4,LeftButton:1,RightButton:2},
  px7Cassette:{stage:1,seatDepth:80,place(){this.stage=2}},
  ejectPx7MagazineCassette:r=>{calls.push(["mouth-route",r]);return r===mouth},
  returnPx7MagazineStage:()=>false};
vm.runInNewContext(method("finishPx7MouthAction"),route);
assert.equal(route.finishPx7MouthAction(other,2),false,"never eject a different browsed receipt at the physical rail");
assert.equal(route.finishPx7MouthAction(mouth,2),true);
assert.deepEqual(calls.pop(),["mouth-route",mouth]);
assert.equal(route.finishPx7MouthAction(mouth,4),false,"no feed in cramped room");
route.recorderFullTapeRoom=true;assert.equal(route.finishPx7MouthAction(mouth,4),true);
assert.equal(route.px7Cassette.stage,2);
assert.match(text,/pressedEjectTicket=!pressedStageReceipt && deck\.px7CassetteAtMouth && button===Qt\.RightButton/);
assert.match(text,/else if \(button===Qt\.LeftButton\) px7Cassette\.releaseAt/);
console.log("PX-7 face and rail exact route, stale browse refusal and cramped feed PASS");
