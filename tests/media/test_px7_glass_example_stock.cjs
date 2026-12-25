const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const root=path.resolve(__dirname,"../..");
const read=f=>fs.readFileSync(path.join(root,f),"utf8");
const code=read("widgets/MediaDeckW.qml");
const scope={};
vm.runInNewContext(read("components/Px7DiscStack.js").replace(/^\.pragma library/m,""),scope);
const encoded={};vm.runInNewContext(read("components/Px7EncodedDisc.js").replace(/^\.pragma library/m,""),encoded);
const formats={};
vm.runInNewContext(read("components/MediaFormatArtwork.js"),formats);
const extracted=(start, end)=>code.slice(code.indexOf(start),code.indexOf(end,code.indexOf(start)));
const screen={}, calls=[], seats=[];
const deck={px7TopSeat:null,px7TopEmpty:false,px7SeatedDiscs:[],px7TopFits:r=>c.px7TopFits(r),
    recorderDiscMouth:()=>({x:300,y:400}),isPx7LowerDiscMouth:()=>true};
const c={Px7DiscStack:scope,Px7EncodedDisc:encoded,px7EncodedRecordedDiscs:{},MediaFormats:formats,screen,deck,moduleFace:{},canBrowse:true,slide:1,
    outOfStack:[],windows:[],limit:6,px7TopReady:true,px7TopIdle:()=>true,px7SeatedDiscs:Object.freeze([]),
    px7OggRecordedDisc:null,px7TopMenu:{width:160,height:160,fullDiameter:120,exampleArt:r=>r.art,takePort:{browserSelection:""}},
    notice:"",planDiscPile:(surface,type,point)=>({center:point}),bindPile:()=>{},
    matches:(disc,kind,ref,identity)=>disc.kind===kind && disc.identity===identity,
    px7LooseDiscSurface:{createObject:()=>({launchRecorderReceipt(r){this.disc=r;calls.push(r);return true},destroy(){}})},
    ejectExact:()=>false,cancelPx7TopPreview:()=>seats.push("cancelled")};
vm.runInNewContext(
    extracted("    function px7EncodedReceiptAllowed(","    readonly property bool px7TopEmpty:")+
    extracted("    function px7TopFits(","    function px7TopMountedGrip(")+
    extracted("    function seatPx7Top(","    property var px7LowerDiscHover:")+
    extracted("        function parkFrontExact(","\n    }")+
    extracted("                function ejectFront(","                function selectFront("),c);
c.ejectedTakeDisc={parkFrontExact:c.parkFrontExact};
const keys=scope.exampleKeys();
assert.equal(keys.join(","),"stock:px7-flac-example,stock:px7-mp3-example,stock:px7-ogg-example,stock:px7-aiff-example,stock:px7-alac-example,stock:px7-wma2-example");
for(const key of keys) {
    const row=scope.exampleFor(key.slice(6));
    const r=scope.makeExample(key,120,row.art);
    assert.equal(r.ref,"");assert.equal(r.number,0);assert.ok(Object.isFrozen(r));
    assert.equal(formats.isBlankDiscKind(r.kind),false,"not an Optical blank kind");
    assert.equal(scope.wavForTop(r,["file:///take.wav"],{"file:///take.wav":"1:2:3"}),"");
    assert.ok(c.px7TopFits(r));
    assert.equal(c.px7TopFits({...r}),false,"mutation not allowed");
    for(const forged of [{identity:"stock:fake"},{diameter:119},{ref:"file:///fake.wav"},{artwork:"unrelated.svg"}])
        assert.equal(c.px7TopFits(Object.freeze({...r,...forged})),false);
    c.frontEntry=key;c.visibleTopReceipt=r;
    assert.equal(c.ejectFront(key,Object.freeze({...r})),false,"exact browse receipt");
    assert.equal(c.ejectFront(key,r),true);
    const surface=c.windows.at(-1);
    c.outOfStack.push(r);
    assert.equal(c.ejectFront(key,r),false,"cannot dispense while it is already out");
    const source={disc:surface.disc,inDiscTransfer:true,
        retireExact(r){if(this.disc!==r)return false;this.disc=null;return true;}};
    c.px7TopLanding={source,disc:r,output:screen,stack:c.px7SeatedDiscs};
    c.seatPx7Top();
    assert.equal(c.px7SeatedDiscs.at(-1),r);
    assert.equal(source.disc,null);
    c.outOfStack.length=0;
    deck.px7SeatedDiscs=c.px7SeatedDiscs;
    assert.equal(c.ejectFront(key,r),false,"cannot dispense while seated");
    const stockArt=read("assets/media/"+row.art);
    assert.match(stockArt,/NO AUDIO|PROVISIONAL STOCK/);
    assert.match(stockArt,/fill-rule="evenodd"/);
}
assert.equal(calls.length,6);
const neutral=["aiff","alac","wma2"].map(mode=>read("assets/media/px7-"+mode+"-provisional.svg").replaceAll(mode.toUpperCase(),"FORMAT"));
assert.ok(neutral.every(svg=>svg===neutral[0]),"one neutral silhouette with only label changes");
assert.match(code,/availableStock: \[miniStock,dataStock,voiceStock\]\.concat\(exampleStock\)/);
assert.match(code,/exampleDiscSeated: !!Px7DiscStack.exampleFor\(deck.px7TopSeat\?\.kind\)/);
assert.match(read("widgets/MediaDeckTakeCapture.qml"),/canRecord: captureSourceReady && !domeRecordMode && !exampleDiscSeated/);
console.log("PX-7 six examples: exact stock -> park -> seat, duplicate refused, no codec permission");
