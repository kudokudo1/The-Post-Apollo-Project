const assert=require("node:assert/strict");
const text=require("node:fs").readFileSync(require("node:path").resolve(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const start=text.indexOf("    function px7PhysicalEjectTicket()");
const end=text.indexOf("    function ejectPx7MagazineCassette()",start);
assert(start>=0&&end>start);
const cd={kind:"take",identity:"real"}, calls=[];
const menu={visible:true,glassSettled:true,slide:1,canBrowse:true,frontEntry:"track",
    visibleTopReceipt:cd,tapeReelBusy:()=>false,
    ejectSeatedExact:r=>(calls.push(["seated",r]),true),
    ejectFront:(entry,r)=>(calls.push(["front",entry,r]),true)};
const c={px7MagazineStage:null,px7MagazineAdmission:null,px7MagazineTapes:[],
    px7MagazineSelection:null,px7MagazineCanEject:false,px7Cassette:{awaitingFeed:false},px7MiniDisc:{hasCart:false},
    menuOpen:true,rightSidePanelOpen:true,recorderControlsReady:true,recorderTakeBrowserOpen:true,
    px7TapeRackView:false,px7TopMenu:menu,recorderInputPickerOpen:false,recorderOutputPickerOpen:false,
    px7TopEmpty:false,px7TopHover:false,px7TopLanding:false,px7TopIdle:()=>true,
    px7TopFits:r=>r.identity!=="invalid",px7TopSeat:null,
    ejectPx7MagazineCassette:()=>(calls.push(["cassette"]),true)};
require("node:vm").runInNewContext(text.slice(start,end),c);
const click=()=>c.executePx7PhysicalEject(c.px7PhysicalEjectTicket());
assert.equal(click(),true); assert.deepEqual(calls.pop(),["front","track",cd]);
const blank={kind:"mini-cdr",identity:"stock:mini-cdr"};
menu.visibleTopReceipt=blank; menu.frontEntry="stock:mini-cdr";
assert.equal(click(),true); assert.deepEqual(calls.pop(),["front","stock:mini-cdr",blank]);
c.px7TopSeat=cd;
assert.equal(click(),true); assert.deepEqual(calls.pop(),["seated",cd]);
const held=c.px7PhysicalEjectTicket(); c.px7TopSeat={...cd};
assert.equal(c.executePx7PhysicalEject(held),false);
const tape={label:"Folder"};
for (const set of [
    v=>c.px7MagazineStage=v?{}:null, v=>c.px7MagazineAdmission=v?{}:null,
    v=>c.px7MagazineTapes=v?[tape]:[],v=>c.px7Cassette.awaitingFeed=v,
    v=>c.px7MiniDisc.hasCart=v,v=>c.px7TapeRackView=v,v=>c.px7TopHover=v,v=>c.px7TopLanding=v,
    v=>c.px7TopEmpty=v,v=>c.recorderInputPickerOpen=v,
    v=>menu.lidRaised=v,v=>menu.glassSettled=!v,v=>menu.slide=v?.5:1,v=>c.px7TopIdle=()=>!v
]) {
    set(true); assert.equal(click(),false); set(false);
}
c.px7MagazineTapes=[tape]; c.px7MagazineSelection=tape; c.px7MagazineCanEject=true;
assert.equal(click(),true); assert.deepEqual(calls.pop(),["cassette"]);
const taped=c.px7PhysicalEjectTicket();
c.px7MagazineTapes=[];c.px7MagazineSelection=null;c.px7MagazineCanEject=false;
assert.equal(c.executePx7PhysicalEject(taped),false);
c.px7TopSeat={kind:"voice-o-graph",identity:"voice"};
assert.equal(click(),false);c.px7TopSeat={kind:"take",identity:"invalid"};
assert.equal(click(),false);assert.equal(calls.length,0);
assert.match(text.slice(text.indexOf("id: cassetteEjectKey"),text.indexOf("id: takeSkipSeat")),/onLeftClicked:[\s\S]*?executePx7PhysicalEject\(exact\)/);
console.log("PX-7 physical eject preserves cassette priority and exact disc dispatch");
